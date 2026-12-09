<?php

namespace App\Controller;

use Symfony\Component\HttpFoundation\JsonResponse;
use Symfony\Component\Routing\Attribute\Route;
use Symfony\Component\Routing\RouterInterface;

/**
 * Racine de l'API.
 *
 * Deux rôles distincts, volontairement séparés :
 *
 *  1. **Health check Render** : Render juge le service sain si "/" renvoie
 *     2xx/3xx. Ce endpoint doit donc rester **toujours 200**, même si la
 *     base de données est indisponible — sinon une panne de base déclencherait
 *     une boucle de redémarrage du service. L'état réel de la base est
 *     rapporté par `GET /api/health` (qui, lui, renvoie 503 en cas de panne).
 *
 *  2. **Carte de l'API** : décrit automatiquement tous les endpoints
 *     exposés (lues dans la collection de routes Symfony), l'environnement,
 *     l'heure UTC et la version du déploiement. Aucune donnée sensible :
 *     seuls les chemins et les méthodes HTTP sont publiés, ce que fait déjà
 *     la documentation `API.md`.
 *
 * Aucun accès base de données ici → réponse toujours rapide, jamais bloquante.
 */
#[Route('/')]
class HomeController
{
    /**
     * Chemins internes Symfony (profiler, erreur, fragments) jamais publiés.
     * Ils n'existent pas en prod mais restent montés en dev.
     */
    private const PREFIXES_INTERDITS = ['_profiler', '_wdt', '_error', '_fragment'];

    public function __construct(private readonly RouterInterface $router)
    {
    }

    #[Route(name: 'home', methods: ['GET'])]
    public function __invoke(): JsonResponse
    {
        return new JsonResponse([
            'service'     => 'smart-greenhouse-api',
            'status'      => 'ok',
            'environment' => $_SERVER['APP_ENV'] ?? $_ENV['APP_ENV'] ?? 'unknown',
            'version'     => self::version(),
            'time'        => (new \DateTimeImmutable('now', new \DateTimeZone('UTC')))
                             ->format('Y-m-d\TH:i:s\Z'),
            'endpoints'   => self::endpoints(),
            'health'      => '/api/health',
            'documentation' => 'API.md',
        ]);
    }

    /**
     * Liste des endpoints publiés, déduite de la collection de routes :
     * impossible d'oublier de la mettre à jour quand une route est ajoutée.
     *
     * @return array<int, array{path: string, methods: array<int, string>}>
     */
    private function endpoints(): array
    {
        $sorties = [];

        foreach ($this->router->getRouteCollection()->all() as $route) {
            $chemin = $route->getPath();

            if ($chemin === '/') {
                continue; // lui-même : redondant
            }
            $interdit = false;
            foreach (self::PREFIXES_INTERDITS as $prefix) {
                if (str_contains($chemin, $prefix)) {
                    $interdit = true;
                    break;
                }
            }
            if ($interdit) {
                continue;
            }

            $methodes = array_values(array_filter(
                $route->getMethods(),
                static fn (string $m): bool => $m !== 'HEAD'
            ));
            if ($methodes === []) {
                $methodes = ['GET']; // route sans méthode explicite = GET
            }

            $sorties[] = ['path' => $chemin, 'methods' => $methodes];
        }

        // Tri déterministe : identique d'une requête à l'autre, lisible en prod
        usort($sorties, static fn (array $a, array $b): int => [$a['path']] <=> [$b['path']]);

        return $sorties;
    }

    /**
     * Version du déploiement, dans l'ordre :
     *   1. variable d'environnement APP_VERSION (définie par Render) ;
     *   2. champ "version" de composer.json s'il existe ;
     *   3. repli "dev".
     * Lu une seule fois puis mis en cache statique.
     */
    private static function version(): string
    {
        static $cache = null;

        if ($cache === null) {
            $cache = $_SERVER['APP_VERSION'] ?? $_ENV['APP_VERSION'] ?? null;

            if (!$cache) {
                $fichier = dirname(__DIR__, 2) . '/composer.json';
                if (is_readable($fichier)) {
                    $json = json_decode((string) file_get_contents($fichier), true);
                    if (is_array($json) && isset($json['version']) && is_string($json['version'])) {
                        $cache = $json['version'];
                    }
                }
            }

            if (!$cache) {
                $cache = 'dev';
            }
        }

        return $cache;
    }
}
