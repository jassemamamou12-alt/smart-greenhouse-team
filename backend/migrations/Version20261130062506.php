<?php

declare(strict_types=1);

namespace DoctrineMigrations;

use Doctrine\DBAL\Schema\Schema;
use Doctrine\Migrations\AbstractMigration;

/**
 * Alignement du schema reel (base Render) sur le mapping Doctrine.
 *
 * Generee par doctrine:migrations:diff apres constat d un desynchronisme
 * qui faisait echouer POST /api/login en 500 en production :
 *   - l entité User lit la colonne "password" alors que la table avait
 *     "password_hash" (creee par Version20261113125132)
 *   - les colonnes temporelles etaient en TIMESTAMPTZ alors que le
 *     mapping attend TIMESTAMP sans fuseau (base en UTC : conversion
 *     sans perte de valeur, verifiee)
 *   - index partiel idx_commands_pending : non exprimable en attributs
 *     Doctrine (diff le supprime), et index unique renomme en
 *     UNIQ_IDENTIFIER_EMAIL (nom declare dans User)
 *
 * Deja appliquee sur la base de production le 30/11/2026 (10 requetes,
 * DDL transactionnel) : au prochain deploy, migrations:migrate ne
 * verra qu une version deja executee.
 */
final class Version20261130062506 extends AbstractMigration
{
    public function getDescription(): string
    {
        return 'Aligne le schema sur le mapping : password_hash -> password, TIMESTAMPTZ -> TIMESTAMP, indexes';
    }

    public function up(Schema $schema): void
    {
        // this up() migration is auto-generated, please modify it to your needs
        $this->addSql('DROP INDEX idx_commands_pending');
        $this->addSql('ALTER TABLE commands ALTER created_at TYPE TIMESTAMP(0) WITHOUT TIME ZONE');
        $this->addSql('ALTER TABLE commands ALTER executed_at TYPE TIMESTAMP(0) WITHOUT TIME ZONE');
        $this->addSql('ALTER TABLE devices ALTER last_seen_at TYPE TIMESTAMP(0) WITHOUT TIME ZONE');
        $this->addSql('ALTER TABLE devices ALTER created_at TYPE TIMESTAMP(0) WITHOUT TIME ZONE');
        $this->addSql('ALTER TABLE measurements ALTER measured_at TYPE TIMESTAMP(0) WITHOUT TIME ZONE');
        $this->addSql('ALTER TABLE measurements ALTER created_at TYPE TIMESTAMP(0) WITHOUT TIME ZONE');
        $this->addSql('ALTER TABLE users ALTER created_at TYPE TIMESTAMP(0) WITHOUT TIME ZONE');
        $this->addSql('ALTER TABLE users RENAME COLUMN password_hash TO password');
        $this->addSql('ALTER INDEX uniq_1483a5e9e7927c74 RENAME TO UNIQ_IDENTIFIER_EMAIL');
    }

    public function down(Schema $schema): void
    {
        // this down() migration is auto-generated, please modify it to your needs
        $this->addSql('ALTER TABLE commands ALTER created_at TYPE TIMESTAMP(0) WITH TIME ZONE');
        $this->addSql('ALTER TABLE commands ALTER executed_at TYPE TIMESTAMP(0) WITH TIME ZONE');
        $this->addSql('CREATE INDEX idx_commands_pending ON commands (device_id) WHERE ((status)::text = \'pending\'::text)');
        $this->addSql('ALTER TABLE devices ALTER last_seen_at TYPE TIMESTAMP(0) WITH TIME ZONE');
        $this->addSql('ALTER TABLE devices ALTER created_at TYPE TIMESTAMP(0) WITH TIME ZONE');
        $this->addSql('ALTER TABLE measurements ALTER measured_at TYPE TIMESTAMP(0) WITH TIME ZONE');
        $this->addSql('ALTER TABLE measurements ALTER created_at TYPE TIMESTAMP(0) WITH TIME ZONE');
        $this->addSql('ALTER TABLE users ALTER created_at TYPE TIMESTAMP(0) WITH TIME ZONE');
        $this->addSql('ALTER TABLE users RENAME COLUMN password TO password_hash');
        $this->addSql('ALTER INDEX uniq_identifier_email RENAME TO uniq_1483a5e9e7927c74');
    }
}
