<?php

namespace App\Http\Controllers\Api\V1;

use App\Models\Document;
use App\Models\PdfArchive;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\BinaryFileResponse;

class DocumentPdfController
{
    public function store(Request $request, string $document): JsonResponse
    {
        $model = Document::query()->findOrFail($document);
        Gate::authorize('uploadPdf', $model);

        $request->validate([
            'file' => [
                'required',
                'file',
                'mimes:pdf',
                'max:'.config('poteau.pdf_max_kb'),
            ],
        ]);

        $file = $request->file('file');
        $contents = (string) file_get_contents($file->getRealPath());
        $sha256 = hash('sha256', $contents);

        $archive = PdfArchive::query()
            ->where('document_id', $model->id)
            ->where('sha256', $sha256)
            ->first();

        if ($archive === null) {
            $path = 'pdfs/'.$model->id.'/'.$sha256.'.pdf';
            $disk = (string) config('poteau.pdf_disk');

            Storage::disk($disk)->put($path, $contents, ['visibility' => 'private']);

            $archive = PdfArchive::query()->create([
                'id' => (string) Str::uuid(),
                'document_id' => $model->id,
                'document_revision' => $model->server_revision,
                'sha256' => $sha256,
                'r2_key' => $path,
                'size' => strlen($contents),
                'mime' => 'application/pdf',
                'uploaded_by' => $request->user()->id,
                'client_device_id' => $request->header('X-Device-Id'),
            ]);
        }

        return response()->json([
            'pdf' => [
                'id' => $archive->id,
                'document_id' => $archive->document_id,
                'document_revision' => $archive->document_revision,
                'sha256' => $archive->sha256,
                'size' => $archive->size,
                'mime' => $archive->mime,
                'created_at' => $archive->created_at?->toIso8601String(),
            ],
        ], $archive->wasRecentlyCreated ? 201 : 200);
    }

    public function show(string $document): JsonResponse|BinaryFileResponse
    {
        $model = Document::query()->findOrFail($document);
        Gate::authorize('view', $model);

        $archive = PdfArchive::query()
            ->where('document_id', $model->id)
            ->latest()
            ->firstOrFail();

        $disk = (string) config('poteau.pdf_disk');
        $storage = Storage::disk($disk);

        if (! $storage->exists($archive->r2_key)) {
            abort(404, 'PDF introuvable.');
        }

        if ($disk === 'local') {
            return response()->file($storage->path($archive->r2_key), [
                'Content-Type' => 'application/pdf',
            ]);
        }

        $expiresAt = now()->addMinutes(5);

        return response()->json([
            'url' => $storage->temporaryUrl($archive->r2_key, $expiresAt),
            'expires_at' => $expiresAt->toIso8601String(),
            'sha256' => $archive->sha256,
            'size' => $archive->size,
        ]);
    }
}
