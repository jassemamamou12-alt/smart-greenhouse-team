<?php

namespace App\Tests\Controller;

use App\Entity\User;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Test\WebTestCase;

final class AuthControllerTest extends WebTestCase
{
    public function testRegisterLoginAndMeFlow(): void
    {
        $client = static::createClient();
        $email = 'test_user_' . bin2hex(random_bytes(4)) . '@example.com';
        $password = 'serre2026';

        try {
            // 1. Inscription valide -> 201
            $client->request('POST', '/api/register', [], [], [
                'CONTENT_TYPE' => 'application/json',
            ], json_encode([
                'email' => $email,
                'password' => $password,
                'fullName' => 'Test Utilisateur',
            ]));

            self::assertResponseStatusCodeSame(201);
            $regData = json_decode($client->getResponse()->getContent(), true);
            self::assertSame($email, $regData['email']);
            self::assertSame('Test Utilisateur', $regData['fullName']);

            // 2. Doublon d'email -> 409
            $client->request('POST', '/api/register', [], [], [
                'CONTENT_TYPE' => 'application/json',
            ], json_encode([
                'email' => $email,
                'password' => $password,
                'fullName' => 'Test Doublon',
            ]));
            self::assertResponseStatusCodeSame(409);

            // 3. Login valide -> 200 + JWT
            $client->request('POST', '/api/login', [], [], [
                'CONTENT_TYPE' => 'application/json',
            ], json_encode([
                'email' => $email,
                'password' => $password,
            ]));

            self::assertResponseStatusCodeSame(200);
            $loginData = json_decode($client->getResponse()->getContent(), true);
            self::assertArrayHasKey('token', $loginData);
            $token = $loginData['token'];

            // 4. Appel /api/me avec JWT -> 200
            $client->request('GET', '/api/me', [], [], [
                'HTTP_AUTHORIZATION' => 'Bearer ' . $token,
            ]);
            self::assertResponseStatusCodeSame(200);
            $meData = json_decode($client->getResponse()->getContent(), true);
            self::assertSame($email, $meData['email']);

            // 5. Mauvais mot de passe -> 401
            $client->request('POST', '/api/login', [], [], [
                'CONTENT_TYPE' => 'application/json',
            ], json_encode([
                'email' => $email,
                'password' => 'mauvais_mdp',
            ]));
            self::assertResponseStatusCodeSame(401);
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

    public function testRegisterValidationFailsOnInvalidPayload(): void
    {
        $client = static::createClient();
        $client->request('POST', '/api/register', [], [], [
            'CONTENT_TYPE' => 'application/json',
        ], json_encode([
            'email' => 'not-an-email',
            'password' => '123',
            'fullName' => '',
        ]));

        self::assertResponseStatusCodeSame(422);
        $data = json_decode($client->getResponse()->getContent(), true);
        self::assertSame('validation_failed', $data['error']['code']);
    }
}
