<?php

namespace App\Controller;

use App\Entity\Device;
use App\Entity\Measurement;
use App\Entity\Sensor;
use Doctrine\ORM\EntityManagerInterface;
use Symfony\Bundle\FrameworkBundle\Controller\AbstractController;
use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\HttpFoundation\Request;
use Symfony\Component\HttpFoundation\Response;
use Symfony\Component\Routing\Attribute\Route;
use Symfony\Component\Security\Http\Attribute\IsGranted;

#[Route('/api')]
class MeasurementController extends AbstractController
{
    private const VALID_RANGES = [
        'temperature'   => [-10.0, 60.0],
        'air_humidity'  => [0.0, 100.0],
        'light'         => [0.0, 100.0],
        'soil_moisture' => [0.0, 100.0],
    ];

    // #[Route('/measurements', name: 'api_measurements_create', methods: ['POST'])]
    public function create(Request $request, EntityManagerInterface $em): JsonResponse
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
                'error' => ['code' => 'unauthorized', 'message' => 'Jeton appareil invalide ou appareil inactif']
            ], Response::HTTP_UNAUTHORIZED);
        }

        $data = json_decode($request->getContent(), true);
        if (!is_array($data) || empty($data['readings']) || !is_array($data['readings'])) {
            return $this->json([
                'error' => ['code' => 'bad_request', 'message' => 'JSON invalide ou tableau readings manquant']
            ], Response::HTTP_BAD_REQUEST);
        }

        if (isset($data['deviceId']) && (int) $data['deviceId'] !== $device->getId()) {
            return $this->json([
                'error' => ['code' => 'forbidden', 'message' => 'deviceId ne correspond pas au jeton']
            ], Response::HTTP_FORBIDDEN);
        }

        $measuredAt = new \DateTimeImmutable();
        if (!empty($data['measuredAt'])) {
            try {
                $measuredAt = new \DateTimeImmutable($data['measuredAt']);
            } catch (\Exception) {
                return $this->json([
                    'error' => ['code' => 'bad_request', 'message' => 'Format measuredAt invalide (ISO 8601 attendu)']
                ], Response::HTTP_BAD_REQUEST);
            }
        }

        $details = [];
        $toPersist = [];

        foreach ($data['readings'] as $idx => $reading) {
            $sensorType = $reading['sensor'] ?? null;
            $value = $reading['value'] ?? null;

            if (!$sensorType || !isset(self::VALID_RANGES[$sensorType])) {
                $details[] = ['field' => "readings[$idx].sensor", 'message' => 'Type de capteur inconnu'];
                continue;
            }

            if (!is_numeric($value)) {
                $details[] = ['field' => "readings[$idx].value", 'message' => 'Valeur numérique attendue'];
                continue;
            }

            [$min, $max] = self::VALID_RANGES[$sensorType];
            $floatVal = (float) $value;
            if ($floatVal < $min || $floatVal > $max) {
                $details[] = ['field' => "readings[$idx].value", 'message' => "Valeur hors plage ($min à $max)"];
                continue;
            }

            $sensor = $em->getRepository(Sensor::class)->findOneBy([
                'device' => $device,
                'type' => $sensorType,
            ]);

            if (!$sensor) {
                $details[] = ['field' => "readings[$idx].sensor", 'message' => 'Capteur non configuré sur cet appareil'];
                continue;
            }

            // Vérification anti-doublon RG4 (sensor_id + measured_at)
            $existing = $em->getRepository(Measurement::class)->findOneBy([
                'sensor' => $sensor,
                'measuredAt' => $measuredAt,
            ]);
            if ($existing) {
                return $this->json([
                    'error' => ['code' => 'conflict', 'message' => 'Mesure déjà enregistrée pour cet instant']
                ], Response::HTTP_CONFLICT);
            }

            $measurement = new Measurement();
            $measurement->setSensor($sensor);
            $measurement->setValue($floatVal);
            $measurement->setMeasuredAt($measuredAt);
            $toPersist[] = $measurement;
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

        foreach ($toPersist as $m) {
            $em->persist($m);
        }
        $device->setLastSeenAt(new \DateTimeImmutable());
        $em->flush();

        return $this->json([
            'statut' => 'enregistre',
            'count' => count($toPersist),
            'measuredAt' => $measuredAt->format(\DateTimeInterface::ATOM),
        ], Response::HTTP_CREATED);
    }

    #[Route('/devices/{id<\d+>}/measurements', name: 'api_device_measurements', methods: ['GET'])]
    #[IsGranted('IS_AUTHENTICATED_FULLY')]
    public function history(int $id, Request $request, EntityManagerInterface $em): JsonResponse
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

        $limit = min(max((int) $request->query->get('limit', 50), 1), 500);
        $sensorFilter = $request->query->get('sensor');
        $from = $request->query->get('from');
        $to = $request->query->get('to');

        $qb = $em->createQueryBuilder()
            ->select('m', 's')
            ->from(Measurement::class, 'm')
            ->join('m.sensor', 's')
            ->where('s.device = :device')
            ->setParameter('device', $device)
            ->orderBy('m.measuredAt', 'DESC')
            ->setMaxResults($limit);

        if ($sensorFilter) {
            $qb->andWhere('s.type = :type')->setParameter('type', $sensorFilter);
        }
        if ($from) {
            $qb->andWhere('m.measuredAt >= :from')->setParameter('from', new \DateTimeImmutable($from));
        }
        if ($to) {
            $qb->andWhere('m.measuredAt <= :to')->setParameter('to', new \DateTimeImmutable($to));
        }

        /** @var Measurement[] $measurements */
        $measurements = $qb->getQuery()->getResult();

        $result = array_map(fn(Measurement $m) => [
            'id' => (int) $m->getId(),
            'deviceId' => $device->getId(),
            'sensor' => $m->getSensor()->getType(),
            'value' => $m->getValue(),
            'unit' => $m->getSensor()->getUnit(),
            'measuredAt' => $m->getMeasuredAt()->format(\DateTimeInterface::ATOM),
        ], $measurements);

        return $this->json($result);
    }
}