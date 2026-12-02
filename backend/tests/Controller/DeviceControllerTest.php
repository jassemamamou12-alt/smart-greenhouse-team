<?php

namespace App\Tests\Controller;

use App\Entity\Device;
use App\Entity\User;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Test\WebTestCase;

final class DeviceControllerTest extends WebTestCase
{
    public function testDevicesEndpointRequiresJwt(): void
    {
        $client = static::createClient();
        $client->request('GET', '/api/devices', [], [], [
            'HTTP_ACCEPT' => 'application/ld+json',
        ]);

        self::assertResponseStatusCodeSame(401);
    }

    public function testDeviceCrudWithJwt(): void
    {
        $client = static::createClient();
        $email = 'device_owner_' . bin2hex(random_bytes(4)) . '@example.com';
        $password = 'serre2026';

        try {
            // 1. Inscription -> 201
            $client->request('POST', '/api/register', [], [], [
                'CONTENT_TYPE' => 'application/json',
                'HTTP_ACCEPT' => 'application/json',
            ], json_encode([
                'email' => $email,
                'password' => $password,
                'fullName' => 'Owner Test',
            ]));
            self::assertResponseStatusCodeSame(201);
            $userId = json_decode($client->getResponse()->getContent(), true)['id'];

            // 2. Login -> 200 + JWT
            $client->request('POST', '/api/login', [], [], [
                'CONTENT_TYPE' => 'application/json',
                'HTTP_ACCEPT' => 'application/json',
            ], json_encode([
                'email' => $email,
                'password' => $password,
            ]));
            $token = json_decode($client->getResponse()->getContent(), true)['token'];

            // 3. Preparation d'un appareil lie a cet utilisateur
            /** @var EntityManagerInterface $em */
            $em = static::getContainer()->get('doctrine.orm.entity_manager');
            $user = $em->getRepository(User::class)->find($userId);

            $device = new Device();
            $device->setOwner($user);
            $device->setName('Serre Test PHPUnit');
            $device->setLocation('Parcelle Ouest');
            $device->setApiTokenHash(hash('sha256', 'phpunit-token-' . bin2hex(random_bytes(8))));
            $device->setIsActive(true);
            $em->persist($device);
            $em->flush();
            $deviceId = $device->getId();

            $authHeaders = [
                'CONTENT_TYPE' => 'application/ld+json',
                'HTTP_ACCEPT' => 'application/ld+json',
                'HTTP_AUTHORIZATION' => 'Bearer ' . $token,
            ];

            // 4. LIST -> 200
            $client->request('GET', '/api/devices', [], [], $authHeaders);
            self::assertResponseStatusCodeSame(200);

            // 5. SHOW -> 200
            $client->request('GET', '/api/devices/' . $deviceId, [], [], $authHeaders);
            self::assertResponseStatusCodeSame(200);
            $shown = json_decode($client->getResponse()->getContent(), true);
            self::assertSame('Serre Test PHPUnit', $shown['name']);

            // 6. UPDATE -> 200
            $client->request('PUT', '/api/devices/' . $deviceId, [], [], $authHeaders, json_encode([
                'owner' => '/api/users/' . $userId,
                'name' => 'Serre Test Modifiee',
                'location' => 'Toit',
                'isActive' => false,
            ]));
            self::assertResponseStatusCodeSame(200);
            $updated = json_decode($client->getResponse()->getContent(), true);
            self::assertSame('Serre Test Modifiee', $updated['name']);
            self::assertFalse($updated['isActive']);

            // 7. DELETE -> 204
            $client->request('DELETE', '/api/devices/' . $deviceId, [], [], $authHeaders);
            self::assertResponseStatusCodeSame(204);
        } finally {
            /** @var EntityManagerInterface $em */
            $em = static::getContainer()->get('doctrine.orm.entity_manager');
            $user = $em->getRepository(User::class)->findOneBy(['email' => $email]);
            if ($user) {
                $em->remove($user);
                $em->flush();
            }
        }
    }
}
