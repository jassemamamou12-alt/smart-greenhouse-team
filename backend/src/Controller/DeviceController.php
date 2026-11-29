<?php

namespace App\Controller;

use App\Entity\Device;
use App\Entity\Sensor;
use App\Entity\User;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\Routing\Attribute\Route;
use Symfony\Component\Security\Http\Attribute\IsGranted;

#[Route('/api/devices')]
#[IsGranted('IS_AUTHENTICATED_FULLY')]
class DeviceController extends AbstractController
{
    #[Route('', name: 'api_devices_index', methods: ['GET'])]
    public function index(EntityManagerInterface $em): JsonResponse
    {
        /** @var User $user */
        $user = $this->getUser();
        $devices = $em->getRepository(Device::class)->findBy(['owner' => $user], ['id' => 'ASC']);

        $data = array_map(fn(Device $d) => $this->serializeDevice($d), $devices);

        return $this->json($data);
    }

    #[Route('', name: 'api_devices_create', methods: ['POST'])]
    public function create(Request $request, EntityManagerInterface $em): JsonResponse
    {
        /** @var User $user */
        $user = $this->getUser();
        $data = json_decode($request->getContent(), true);

        if (!$data || empty(trim($data['name'] ?? ''))) {
            return $this->json([
                'error' => [
                    'code' => 'validation_failed',
                    'message' => 'Donnees invalides',
                    'details' => [['field' => 'name', 'message' => 'Le nom de l\'appareil est obligatoire']]
                ]
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        // Génération du token ESP32 : seul le hash SHA-256 est stocké en base (RG8)
        $plainToken = bin2hex(random_bytes(32));
        $tokenHash = hash('sha256', $plainToken);

        $device = new Device();
        $device->setOwner($user);
        $device->setName(trim($data['name']));
        $device->setLocation(isset($data['location']) ? trim($data['location']) : null);
        $device->setApiTokenHash($tokenHash);
        $device->setIsActive($data['isActive'] ?? true);

        // Création automatique des 4 capteurs du projet (Tableau 9.6)
        $defaultSensors = [
            ['type' => 'temperature',   'unit' => '°C', 'label' => 'Température air'],
            ['type' => 'air_humidity',  'unit' => '%',  'label' => 'Humidité air'],
            ['type' => 'light',         'unit' => '%',  'label' => 'Luminosité'],
            ['type' => 'soil_moisture', 'unit' => '%',  'label' => 'Humidité sol'],
        ];

        foreach ($defaultSensors as $s) {
            $sensor = new Sensor();
            $sensor->setDevice($device);
            $sensor->setType($s['type']);
            $sensor->setUnit($s['unit']);
            $sensor->setLabel($s['label']);
            $em->persist($sensor);
        }

        $em->persist($device);
        $em->flush();

        $response = $this->serializeDevice($device);
        // Renvoyé une seule fois à la création pour le copier dans secrets.h de l'ESP32
        $response['deviceToken'] = $plainToken;

        return $this->json($response, Response::HTTP_CREATED, [
            'Location' => '/api/devices/' . $device->getId()
        ]);
    }

    #[Route('/{id<\d+>}', name: 'api_devices_show', methods: ['GET'])]
    public function show(int $id, EntityManagerInterface $em): JsonResponse
    {
        $device = $this->findOwnedDeviceOrError($id, $em);
        if ($device instanceof JsonResponse) {
            return $device;
        }

        return $this->json($this->serializeDevice($device));
    }

    #[Route('/{id<\d+>}', name: 'api_devices_update', methods: ['PUT'])]
    public function update(int $id, Request $request, EntityManagerInterface $em): JsonResponse
    {
        $device = $this->findOwnedDeviceOrError($id, $em);
        if ($device instanceof JsonResponse) {
            return $device;
        }

        $data = json_decode($request->getContent(), true);
        if (!$data || empty(trim($data['name'] ?? ''))) {
            return $this->json([
                'error' => [
                    'code' => 'validation_failed',
                    'message' => 'Donnees invalides',
                    'details' => [['field' => 'name', 'message' => 'Le nom est obligatoire']]
                ]
            ], Response::HTTP_UNPROCESSABLE_ENTITY);
        }

        $device->setName(trim($data['name']));
        $device->setLocation(array_key_exists('location', $data) ? $data['location'] : null);
        if (isset($data['isActive'])) {
            $device->setIsActive((bool) $data['isActive']);
        }

        $em->flush();

        return $this->json($this->serializeDevice($device));
    }

    #[Route('/{id<\d+>}', name: 'api_devices_delete', methods: ['DELETE'])]
    public function delete(int $id, EntityManagerInterface $em): JsonResponse
    {
        $device = $this->findOwnedDeviceOrError($id, $em);
        if ($device instanceof JsonResponse) {
            return $device;
        }

        $em->remove($device);
        $em->flush();

        return new JsonResponse(null, Response::HTTP_NO_CONTENT);
    }

    private function findOwnedDeviceOrError(int $id, EntityManagerInterface $em): Device|JsonResponse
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

        return $device;
    }

    private function serializeDevice(Device $d): array
    {
        return [
            'id' => $d->getId(),
            'name' => $d->getName(),
            'location' => $d->getLocation(),
            'isActive' => $d->isActive(),
            'lastSeenAt' => $d->getLastSeenAt()?->format(\DateTimeInterface::ATOM),
            'createdAt' => $d->getCreatedAt()->format(\DateTimeInterface::ATOM),
        ];
    }
}