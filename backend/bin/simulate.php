<?php

/**
 * Simulateur temps reel IoT — Smart Greenhouse (Mission 2)
 * Envoie des mesures plausibles toutes les 12 secondes vers POST /api/measurements
 * en utilisant les jetons d'appareil crees par backend/bin/seed.php.
 *
 * Usage :
 *   php backend/bin/simulate.php
 *   php backend/bin/simulate.php https://smart-greenhouse-api-em2b.onrender.com
 */

$baseUrl = rtrim($argv[1] ?? getenv('API_BASE_URL') ?: 'http://127.0.0.1:8000', '/');
$intervalSeconds = 12;

$devices = [
    [
        'name' => 'serre-nord',
        'token' => 'seed-token-serre-nord-2026-smart-greenhouse-dev-0001',
        'state' => [
            'temperature'   => 23.4,
            'air_humidity'  => 61.0,
            'light'         => 74.0,
            'soil_moisture' => 46.5,
        ],
    ],
    [
        'name' => 'serre-sud',
        'token' => 'seed-token-serre-sud-2026-smart-greenhouse-dev-0002',
        'state' => [
            'temperature'   => 25.1,
            'air_humidity'  => 55.0,
            'light'         => 82.0,
            'soil_moisture' => 41.0,
        ],
    ],
    [
        'name' => 'serre-est',
        'token' => 'seed-token-serre-est-2026-smart-greenhouse-dev-0003',
        'state' => [
            'temperature'   => 21.2,
            'air_humidity'  => 68.0,
            'light'         => 60.0,
            'soil_moisture' => 53.0,
        ],
    ],
];

// Bornes valides conformes a API.md (temperature: -10..60, autres: 0..100)
$bounds = [
    'temperature'   => ['min' => 16.0, 'max' => 34.0, 'step' => 0.4],
    'air_humidity'  => ['min' => 35.0, 'max' => 88.0, 'step' => 1.5],
    'light'         => ['min' => 5.0,  'max' => 98.0, 'step' => 2.5],
    'soil_moisture' => ['min' => 25.0, 'max' => 80.0, 'step' => 0.8],
];

echo "=== Simulateur Smart Greenhouse demarre ===\n";
echo "Cible API : {$baseUrl}/api/measurements (intervalle : {$intervalSeconds}s)\n";
echo "Appuie sur Ctrl+C pour arreter.\n\n";

while (true) {
    $nowIso = (new \DateTimeImmutable('now', new \DateTimeZone('UTC')))->format(\DateTimeInterface::ATOM);

    foreach ($devices as &$device) {
        $readings = [];

        foreach ($device['state'] as $sensor => $currentVal) {
            $cfg = $bounds[$sensor];
            $delta = (mt_rand(-100, 100) / 100) * $cfg['step'];
            $nextVal = round(max($cfg['min'], min($cfg['max'], $currentVal + $delta)), 1);
            $device['state'][$sensor] = $nextVal;

            $readings[] = [
                'sensor' => $sensor,
                'value' => $nextVal,
            ];
        }

        $payload = json_encode([
            'readings' => $readings,
            'measuredAt' => $nowIso,
        ], JSON_THROW_ON_ERROR);

        $ch = curl_init("{$baseUrl}/api/measurements");
        curl_setopt_array($ch, [
            CURLOPT_POST => true,
            CURLOPT_RETURNTRANSFER => true,
            CURLOPT_TIMEOUT => 10,
            CURLOPT_HTTPHEADER => [
                'Content-Type: application/json',
                'Accept: application/json',
                'X-Device-Token: ' . $device['token'],
            ],
            CURLOPT_POSTFIELDS => $payload,
        ]);

        $response = curl_exec($ch);
        $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $curlErr = curl_error($ch);
        curl_close($ch);

        $timeLabel = date('H:i:s');
        if ($curlErr !== '') {
            echo "[{$timeLabel}] [ERR] {$device['name']} -> {$curlErr}\n";
        } else {
            $summary = sprintf(
                'T=%.1f°C H=%.1f%% L=%.1f%% Sol=%.1f%%',
                $device['state']['temperature'],
                $device['state']['air_humidity'],
                $device['state']['light'],
                $device['state']['soil_moisture']
            );
            echo "[{$timeLabel}] [HTTP {$httpCode}] {$device['name']} ({$summary}) -> {$response}\n";
        }
    }
    unset($device);

    echo "--- Prochain envoi dans {$intervalSeconds}s ---\n";
    sleep($intervalSeconds);
}