<?php

use App\Entity\Device;
use App\Entity\Measurement;
use App\Entity\Sensor;
use App\Entity\User;
use App\Kernel;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Component\Dotenv\Dotenv;
use Symfony\Component\PasswordHasher\Hasher\PasswordHasherFactory;
use Symfony\Component\PasswordHasher\Hasher\UserPasswordHasher;
use Symfony\Component\Security\Core\User\PasswordAuthenticatedUserInterface;

require dirname(__DIR__).'/vendor/autoload.php';

(new Dotenv())->bootEnv(dirname(__DIR__).'/.env');

$kernel = new Kernel($_SERVER['APP_ENV'] ?? 'dev', (bool) ($_SERVER['APP_DEBUG'] ?? true));
$kernel->boot();
$container = $kernel->getContainer();

/** @var EntityManagerInterface $em */
$em = $container->get('doctrine.orm.entity_manager');
$conn = $em->getConnection();

// Resynchronise les sequences PostgreSQL (SERIAL ou IDENTITY)
foreach (['users', 'devices', 'sensors', 'measurements'] as $table) {
    try {
        $conn->executeStatement(
            "SELECT setval(pg_get_serial_sequence('{$table}', 'id'), COALESCE((SELECT MAX(id) FROM {$table}), 0) + 1, false)"
        );
    } catch (\Throwable) {
        // Ignore si la base n'est pas PostgreSQL (ex: SQLite en test)
    }
}

$hasherFactory = new PasswordHasherFactory([
    PasswordAuthenticatedUserInterface::class => ['algorithm' => 'auto'],
]);
$hasher = new UserPasswordHasher($hasherFactory);

echo "=== Demarrage du seed Smart Greenhouse ===\n";

// 1. Utilisateur admin de demonstration (idempotent)
$email = 'amel@example.com';
$user = $em->getRepository(User::class)->findOneBy(['email' => $email]);

if (!$user) {
    $user = new User();
    $user->setEmail($email);
    $user->setFullName('Amel Ben Ali');
    $user->setRoles(['ROLE_ADMIN']);
    $user->setPassword($hasher->hashPassword($user, 'serre2026'));
    $em->persist($user);
    $em->flush();
    echo "[+] Utilisateur cree : {$email} / serre2026\n";
} else {
    echo "[=] Utilisateur deja existant : {$email}\n";
}

// 2. Definition des 3 serres (devices) + jetons fixes pour le simulateur
$devicesConfig = [
    [
        'name' => 'serre-nord',
        'location' => 'Parcelle Nord - Tomates',
        'rawToken' => 'seed-token-serre-nord-2026-smart-greenhouse-dev-0001',
    ],
    [
        'name' => 'serre-sud',
        'location' => 'Parcelle Sud - Fraises',
        'rawToken' => 'seed-token-serre-sud-2026-smart-greenhouse-dev-0002',
    ],
    [
        'name' => 'serre-est',
        'location' => 'Parcelle Est - Pepiniere',
        'rawToken' => 'seed-token-serre-est-2026-smart-greenhouse-dev-0003',
    ],
];

// 3. Capteurs conformes a API.md (4 types par serre = 12 capteurs au total)
$sensorsMeta = [
    ['type' => 'temperature',   'unit' => '°C', 'label' => 'Temperature air'],
    ['type' => 'air_humidity',  'unit' => '%',  'label' => 'Humidite air'],
    ['type' => 'light',         'unit' => '%',  'label' => 'Luminosite'],
    ['type' => 'soil_moisture', 'unit' => '%',  'label' => 'Humidite sol'],
];

$allSensors = [];
$now = new \DateTimeImmutable('now', new \DateTimeZone('UTC'));

foreach ($devicesConfig as $dCfg) {
    $tokenHash = hash('sha256', $dCfg['rawToken']);
    $device = $em->getRepository(Device::class)->findOneBy(['apiTokenHash' => $tokenHash]);

    if (!$device) {
        $device = new Device();
        $device->setOwner($user);
        $device->setName($dCfg['name']);
        $device->setLocation($dCfg['location']);
        $device->setApiTokenHash($tokenHash);
        $device->setIsActive(true);
        $device->setLastSeenAt($now);
        $em->persist($device);
        $em->flush();
        echo "[+] Device cree : {$dCfg['name']} (id={$device->getId()})\n";
    } else {
        $device->setLastSeenAt($now);
        echo "[=] Device deja existant : {$dCfg['name']} (id={$device->getId()})\n";
    }

    foreach ($sensorsMeta as $sMeta) {
        $sensor = $em->getRepository(Sensor::class)->findOneBy([
            'device' => $device,
            'type' => $sMeta['type'],
        ]);

        if (!$sensor) {
            $sensor = new Sensor();
            $sensor->setDevice($device);
            $sensor->setType($sMeta['type']);
            $sensor->setUnit($sMeta['unit']);
            $sensor->setLabel($sMeta['label']);
            $em->persist($sensor);
            $em->flush();
        }
        $allSensors[] = $sensor;
    }
}

// 4. Generation de ~120 mesures reparties sur les dernieres 24 h (10 points par capteur)
$existingCount = (int) $em->getRepository(Measurement::class)->count([]);

if ($existingCount < 100) {
    $pointsPerSensor = 10; // 12 capteurs x 10 points = 120 mesures sur 24h
    $inserted = 0;

    foreach ($allSensors as $sensor) {
        for ($i = $pointsPerSensor - 1; $i >= 0; $i--) {
            // Un point toutes les ~2h24 sur les 24 dernieres heures
            $minutesAgo = (int) round(($i / ($pointsPerSensor - 1)) * 24 * 60);
            $measuredAt = $now->modify("-{$minutesAgo} minutes");

            // Evite le doublon sur (sensor_id, measured_at)
            $already = $em->getRepository(Measurement::class)->findOneBy([
                'sensor' => $sensor,
                'measuredAt' => $measuredAt,
            ]);
            if ($already) {
                continue;
            }

            // Courbe cyclique plausible selon l'heure
            $hour = (int) $measuredAt->format('H');
            $dayFactor = sin((($hour - 6) / 24) * 2 * M_PI); // pic l'apres-midi, creux la nuit

            $value = match ($sensor->getType()) {
                'temperature'   => round(22.0 + 4.5 * $dayFactor + (mt_rand(-8, 8) / 10), 1),
                'air_humidity'  => round(62.0 - 10.0 * $dayFactor + mt_rand(-3, 3), 1),
                'light'         => round(max(0, min(100, 50.0 + 45.0 * $dayFactor + mt_rand(-5, 5))), 1),
                'soil_moisture' => round(48.0 + (mt_rand(-40, 40) / 10), 1),
                default         => 20.0,
            };

            $m = new Measurement();
            $m->setSensor($sensor);
            $m->setValue($value);
            $m->setMeasuredAt($measuredAt);
            $em->persist($m);
            $inserted++;
        }
    }

    $em->flush();
    echo "[+] {$inserted} nouvelles mesures inserees sur les dernieres 24h.\n";
} else {
    echo "[=] Base deja peuplee ({$existingCount} mesures existantes).\n";
}

echo "\n=== Resume pour le simulateur (Mission 2) ===\n";
foreach ($devicesConfig as $dCfg) {
    echo " - {$dCfg['name']} -> X-Device-Token: {$dCfg['rawToken']}\n";
}
echo "=== Seed termine avec succes ===\n";