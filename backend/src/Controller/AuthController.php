<?php

namespace App\Controller;

use App\Entity\User;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\PasswordHasher\Hasher\UserPasswordHasherInterface;
use Symfony\Component\Routing\Attribute\Route;
use Symfony\Component\Security\Http\Attribute\IsGranted;

class AuthController extends AbstractController
{
    #[Route('/api/register', name: 'api_register', methods: ['POST'])]
    public function register(
        Request $request,
        EntityManagerInterface $em,
        UserPasswordHasherInterface $passwordHasher
    ): JsonResponse {
        $data = json_decode($request->getContent(), true);
        if (!is_array($data)) {
            return $this->json([
                'error' => [
                    'code' => 'bad_request',
                    'message' => 'JSON invalide',
                ],
            ], Response::HTTP_BAD_REQUEST);
        }

        $email = mb_strtolower(trim((string) ($data['email'] ?? '')));
        $password = (string) ($data['password'] ?? '');
        $fullName = trim((string) ($data['fullName'] ?? ($data['name'] ?? '')));

        $details = [];
        if ($email === '' || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            $details[] = ['field' => 'email', 'message' => 'Adresse email invalide ou manquante'];
        }
        if (mb_strlen($password) < 6) {
            $details[] = ['field' => 'password', 'message' => 'Le mot de passe doit contenir au moins 6 caracteres'];
        }
        if ($fullName === '') {
            $details[] = ['field' => 'fullName', 'message' => 'Le nom complet est obligatoire'];
        }

        if ($details !== []) {
            return $this->json([
                'error' => [
                    'code' => 'validation_failed',
                    'message' => 'Donnees invalides',
                    'details' => $details,
                ],
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $existing = $em->getRepository(User::class)->findOneBy(['email' => $email]);
        if ($existing) {
            return $this->json([
                'error' => [
                    'code' => 'email_already_used',
                    'message' => 'Un compte existe deja avec cet email',
                    'details' => [
                        ['field' => 'email', 'message' => 'Cet email est deja utilise'],
                    ],
                ],
            ], Response::HTTP_CONFLICT);
        }

        $user = new User();
        $user->setEmail($email);
        $user->setFullName($fullName);
        $user->setRoles(['ROLE_USER']);
        $user->setPassword($passwordHasher->hashPassword($user, $password));

        $em->persist($user);
        $em->flush();

        return $this->json([
            'id' => $user->getId(),
            'email' => $user->getEmail(),
            'fullName' => $user->getFullName(),
            'roles' => $user->getRoles(),
            'createdAt' => $user->getCreatedAt()?->format(\DateTimeInterface::ATOM),
        ], Response::HTTP_CREATED);
    }

    #[Route('/api/me', name: 'api_me', methods: ['GET'])]
    #[IsGranted('IS_AUTHENTICATED_FULLY')]
    public function me(): JsonResponse
    {
        /** @var User $user */
        $user = $this->getUser();

        return $this->json([
            'id' => $user->getId(),
            'email' => $user->getEmail(),
            'fullName' => $user->getFullName(),
            'roles' => $user->getRoles(),
            'createdAt' => $user->getCreatedAt()?->format(\DateTimeInterface::ATOM),
        ]);
    }
}
