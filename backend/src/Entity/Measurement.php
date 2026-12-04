<?php

namespace App\Entity;

use ApiPlatform\Metadata\ApiResource;
use ApiPlatform\Metadata\Delete;
use ApiPlatform\Metadata\Get;
use ApiPlatform\Metadata\GetCollection;
use ApiPlatform\Metadata\Post;
use App\Controller\MeasurementController;
use App\Repository\MeasurementRepository;
use Doctrine\DBAL\Types\Types;
use Doctrine\ORM\Mapping as ORM;
use Symfony\Component\Serializer\Attribute\Groups;

#[ORM\Entity(repositoryClass: MeasurementRepository::class)]
#[ORM\Table(name: 'measurements')]
#[ORM\UniqueConstraint(name: 'uq_measurements_sensor_time', columns: ['sensor_id', 'measured_at'])]
#[ApiResource(
    operations: [
        new GetCollection(),
        new Get(),
        new Post(
            uriTemplate: '/measurements',
            controller: MeasurementController::class . '::create',
            read: false,
            deserialize: false,
            validate: false,
            write: false,
            name: 'api_measurements_create',
        ),
        new Delete(),
    ],
    normalizationContext: ['groups' => ['measurement:read']],
    denormalizationContext: ['groups' => ['measurement:write']],
)]
class Measurement
{
    #[ORM\Id]
    #[ORM\GeneratedValue]
    #[ORM\Column(type: Types::BIGINT)]
    #[Groups(['measurement:read'])]
    private ?string $id = null;

    #[ORM\ManyToOne(inversedBy: 'measurements')]
    #[ORM\JoinColumn(name: 'sensor_id', referencedColumnName: 'id', nullable: false, onDelete: 'CASCADE')]
    #[Groups(['measurement:read', 'measurement:write'])]
    private ?Sensor $sensor = null;

    #[ORM\Column]
    #[Groups(['measurement:read', 'measurement:write'])]
    private ?float $value = null;

    #[ORM\Column]
    #[Groups(['measurement:read', 'measurement:write'])]
    private ?\DateTimeImmutable $measuredAt = null;

    #[ORM\Column]
    #[Groups(['measurement:read'])]
    private ?\DateTimeImmutable $createdAt = null;

    public function __construct()
    {
        $this->createdAt = new \DateTimeImmutable();
    }

    public function getId(): ?string
    {
        return $this->id;
    }

    public function getSensor(): ?Sensor
    {
        return $this->sensor;
    }

    public function setSensor(?Sensor $sensor): static
    {
        $this->sensor = $sensor;

        return $this;
    }

    public function getValue(): ?float
    {
        return $this->value;
    }

    public function setValue(float $value): static
    {
        $this->value = $value;

        return $this;
    }

    public function getMeasuredAt(): ?\DateTimeImmutable
    {
        return $this->measuredAt;
    }

    public function setMeasuredAt(\DateTimeImmutable $measuredAt): static
    {
        $this->measuredAt = $measuredAt;

        return $this;
    }

    public function getCreatedAt(): ?\DateTimeImmutable
    {
        return $this->createdAt;
    }

    public function setCreatedAt(\DateTimeImmutable $createdAt): static
    {
        $this->createdAt = $createdAt;

        return $this;
    }
}