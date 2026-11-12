<?php

namespace Database\Seeders;

use App\Enums\RevisionChangeKind;
use App\Models\CompanySettings;
use App\Services\Sync\RevisionService;
use Illuminate\Database\Seeder;

class CompanySettingsSeeder extends Seeder
{
    public function run(): void
    {
        if (CompanySettings::query()->whereKey(1)->exists()) {
            return;
        }

        $settings = CompanySettings::query()->create([
            'id' => 1,
            'city_id' => config('poteau.default_city_id'),
            'name' => 'ETS POTEAU TECK',
            'activities' => 'Location de matériels de construction · Vente de bois de teck',
            'address' => 'Savè, Maison Klébo, en face de Von Cavèca · Bénin',
            'phone1' => '+229 97 12 34 56',
            'phone2' => '+229 96 78 90 12',
            'email' => 'poteautek@gmail.com',
            'rccm' => 'RB/ABC/2024/A/12345',
            'ifu' => '3202501234567',
            'footer_text' => 'Merci de votre confiance.',
            'contract_text' => "Le locataire est responsable du matériel loué en cas de vol, de casse ou de perte. "
                ."Il s'engage à le restituer en bon état et dans les délais convenus. "
                .'Tout matériel endommagé ou perdu sera facturé à 2 200 F CFA par planche et '
                .'1 000 F CFA par chandelle. Tout retard entraîne un supplément de paiement. '
                .'En cas de perte du présent document, le propriétaire reste en droit de se '
                .'référer à ses registres.',
            'accent_color_value' => 0xFF1F7A4D,
            'owner_name' => 'Armel',
            'employee_name' => 'Employé',
            'client_updated_at' => null,
        ]);

        $revision = app(RevisionService::class)->next(
            'settings',
            '1',
            null,
            RevisionChangeKind::Upsert,
        );

        $settings->forceFill(['server_revision' => $revision])->save();
    }
}
