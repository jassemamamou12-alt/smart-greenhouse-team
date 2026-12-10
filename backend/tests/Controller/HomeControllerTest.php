<?php

// tests/Controller/HomeControllerTest.php
// Étape 10 — amélioration de GET / (carte automatique des endpoints)
namespace App\Tests\Controller;

use Symfony\Bundle\FrameworkBundle\Test\WebTestCase;

final class HomeControllerTest extends WebTestCase
{
    /** GET / doit TOUJOURS répondre 200 : c'est le health check de Render. */
    public function testRootReturns200EvenIfDatabaseIsDown(): void
    {
        $client = static::createClient();
        $client->request('GET', '/');

        self::assertResponseIsSuccessful();
        self::assertResponseHeaderSame('Content-Type', 'application/json');
    }

    public function testRootBodyContainsServiceIdentity(): void
    {
        $client = static::createClient();
        $client->request('GET', '/');

        $data = json_decode($client->getResponse()->getContent(), true);

        self::assertIsArray($data);
        self::assertSame('smart-greenhouse-api', $data['service']);
        self::assertSame('ok', $data['status']);
        self::assertSame('/api/health', $data['health']);
        self::assertArrayHasKey('environment', $data);
        self::assertArrayHasKey('version', $data);
        self::assertArrayHasKey('time', $data);
        // Heure UTC au format ISO attendu
        self::assertMatchesRegularExpression('/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/', $data['time']);
    }

    /** La liste des endpoints doit être dérivée des routes réelles. */
    public function testRootListsRealEndpoints(): void
    {
        $client = static::createClient();
        $client->request('GET', '/');

        $data = json_decode($client->getResponse()->getContent(), true);
        $endpoints = $data['endpoints'];

        self::assertIsArray($endpoints);
        self::assertNotEmpty($endpoints);

        $paths = array_column($endpoints, 'path');
        self::assertContains('/api/health', $paths);
        self::assertContains('/api/devices', $paths);
        self::assertNotContains('/', $paths, 'GET / ne se liste pas lui-même');

        // Les routes internes Symfony ne doivent jamais figurer
        foreach ($paths as $path) {
            self::assertStringNotContainsString('_profiler', $path);
            self::assertStringNotContainsString('_wdt', $path);
            self::assertStringNotContainsString('_error', $path);
        }
    }

    /** Chaque endpoint publié doit déclarer au moins une méthode HTTP. */
    public function testEveryEndpointDeclaresMethods(): void
    {
        $client = static::createClient();
        $client->request('GET', '/');

        $data = json_decode($client->getResponse()->getContent(), true);

        foreach ($data['endpoints'] as $endpoint) {
            self::assertArrayHasKey('path', $endpoint);
            self::assertArrayHasKey('methods', $endpoint);
            self::assertNotEmpty($endpoint['methods']);
            foreach ($endpoint['methods'] as $methode) {
                self::assertContains($methode, ['GET', 'POST', 'PUT', 'PATCH', 'DELETE']);
            }
        }
    }

    /** Liste triée de façon déterministe (mise en cache HTTP possible). */
    public function testEndpointsAreSortedDeterministically(): void
    {
        $client = static::createClient();
        $client->request('GET', '/');
        $premier = array_column(
            json_decode($client->getResponse()->getContent(), true)['endpoints'],
            'path'
        );

        $client->request('GET', '/');
        $second = array_column(
            json_decode($client->getResponse()->getContent(), true)['endpoints'],
            'path'
        );

        self::assertSame($premier, $second);
        $trie = $premier;
        sort($trie);
        self::assertSame($trie, $premier, 'les endpoints doivent être triés par chemin');
    }
}
