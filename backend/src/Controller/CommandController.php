<?php

namespace App\Controller;

use App\Entity\Command;
use App\Entity\Device;
use App\Entity\User;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\Routing\Attribute\Route;
use Symfony\Component\Security\Http\Attribute\IsGranted;

#[Route('/api')]
class CommandController extends AbstractController
{
    private const ALLOWED_ACTUATORS = ['pump', 'led', 'fan', 'servo'];

    #[Route('/devices/{id<\d+>}/commands', name: 'api_commands_create', methods: ['POST'])]
    #[IsGranted('IS_AUTHENTICATED_FULLY')]
    public function create(int $id, Request $request, EntityManagerInterface $em): JsonResponse
    {
        $device = $em->getRepository(Device::class)->find($id);
        if (!$device) {
            return $this->json([
                'error' => ['code' => 'device_not_found', 'message' => 'Appareil introuvable']
            ], Response::HTTP_NOT_FOUND);
        }

        if ($device->getOwner() !== $this->getUser()) {
            return $this->json([
                'error' => ['code' => 'forbidden', 'message' => 'Accès refusé à cet appareil']
            ], Response::HTTP_FORBIDDEN);
        }

        $data = json_decode($request->getContent(), true);
        if (!is_array($data)) {
            return $this->json([
                'error' => ['code' => 'bad_request', 'message' => 'JSON invalide']
            ], Response::HTTP_BAD_REQUEST);
        }

        $details = [];
        $actuator = $data['actuator'] ?? '';
        $action = $data['action'] ?? '';
        $duration = $data['durationSeconds'] ?? null;

        if (!in_array($actuator, self::ALLOWED_ACTUATORS, true)) {
            $details[] = ['field' => 'actuator', 'message' => 'Actionneur invalide (pump, led, fan, servo)'];
        }
        if (!in_array($action, ['on', 'off'], true)) {
            $details[] = ['field' => 'action', 'message' => 'Action invalide (on ou off)'];
        }
        if ($duration !== null && (!is_int($duration) || $duration <= 0 || $duration > 1800)) {
            $details[] = ['field' => 'durationSeconds', 'message' => 'Durée invalide (1 à 1800 secondes max)'];
        }

        if (!empty($details)) {
            return $this->json([
                'error' => [
                    'code' => 'validation_failed',
                    'message' => 'Donnees invalides',
                    'details' => $details,
                ]
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        /** @var User $user */
        $user = $this->getUser();

        $command = new Command();
        $command->setDevice($device);
        $command->setCreatedBy($user);
        $command->setActuator($actuator);
        $command->setAction($action);
        $command->setDurationSeconds($duration);
        $command->setStatus('pending');

        $em->persist($command);
        $em->flush();

        return $this->json($this->serializeCommand($command), Response::HTTP_CREATED, [
            'Location' => '/api/commands/' . $command->getId()
        ]);
    }

    #[Route('/devices/{id<\d+>}/commands', name: 'api_commands_pending', methods: ['GET'])]
    public function listForDevice(int $id, Request $request, EntityManagerInterface $em): JsonResponse
    {
        $device = $this->authenticateDevice($request, $em);
        if ($device instanceof JsonResponse) {
            return $device;
        }

        if ($device->getId() !== $id) {
            return $this->json([
                'error' => ['code' => 'forbidden', 'message' => 'Jeton non valide pour cet appareil']
            ], Response::HTTP_FORBIDDEN);
        }

        $criteria = ['device' => $device];
        $status = $request->query->get('status');
        if ($status) {
            $criteria['status'] = $status;
        }

        $commands = $em->getRepository(Command::class)->findBy($criteria, ['id' => 'ASC']);

        return $this->json(array_map(fn(Command $c) => $this->serializeCommand($c), $commands));
    }

    #[Route('/commands/{id<\d+>}', name: 'api_commands_update_status', methods: ['PATCH'])]
    public function updateStatus(int $id, Request $request, EntityManagerInterface $em): JsonResponse
    {
        $device = $this->authenticateDevice($request, $em);
        if ($device instanceof JsonResponse) {
            return $device;
        }

        $command = $em->getRepository(Command::class)->find($id);
        if (!$command) {
            return $this->json([
                'error' => ['code' => 'command_not_found', 'message' => 'Commande introuvable']
            ], Response::HTTP_NOT_FOUND);
        }

        if ($command->getDevice() !== $device) {
            return $this->json([
                'error' => ['code' => 'forbidden', 'message' => 'Cette commande n\'appartient pas à cet appareil']
            ], Response::HTTP_FORBIDDEN);
        }

        $data = json_decode($request->getContent(), true);
        $newStatus = $data['status'] ?? '';
        if (!in_array($newStatus, ['executed', 'failed'], true)) {
            return $this->json([
                'error' => [
                    'code' => 'validation_failed',
                    'message' => 'Donnees invalides',
                    'details' => [['field' => 'status', 'message' => 'Statut attendu : executed ou failed']]
                ]
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $command->setStatus($newStatus);
        if ($newStatus === 'executed') {
            $command->setExecutedAt(new \DateTimeImmutable());
        }
        $em->flush();

        return $this->json($this->serializeCommand($command));
    }

    private function authenticateDevice(Request $request, EntityManagerInterface $em): Device|JsonResponse
    {
        $plainToken = $request->headers->get('X-Device-Token');
        if (!$plainToken) {
            return $this->json([
                'error' => ['code' => 'unauthorized', 'message' => 'En-tête X-Device-Token manquant']
            ], Response::HTTP_UNAUTHORIZED);
        }

        $device = $em->getRepository(Device::class)->findOneBy([
            'apiTokenHash' => hash('sha256', $plainToken)
        ]);

        if (!$device || !$device->isActive()) {
            return $this->json([
                'error' => ['code' => 'unauthorized', 'message' => 'Jeton appareil invalide']
            ], Response::HTTP_UNAUTHORIZED);
        }

        return $device;
    }

    private function serializeCommand(Command $c): array
    {
        return [
            'id' => $c->getId(),
            'deviceId' => $c->getDevice()->getId(),
            'actuator' => $c->getActuator(),
            'action' => $c->getAction(),
            'durationSeconds' => $c->getDurationSeconds(),
            'status' => $c->getStatus(),
            'createdAt' => $c->getCreatedAt()->format(\DateTimeInterface::ATOM),
            'executedAt' => $c->getExecutedAt()?->format(\DateTimeInterface::ATOM),
        ];
    }
}