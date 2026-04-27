#!/bin/bash
# =============================================================================
# run-tests.sh — Lance tous les tests du projet EtuBibliotheque
# =============================================================================
#
# CE SCRIPT FAIT 3 CHOSES DANS L'ORDRE :
#   1. Lance les 33 tests backend (JUnit + Mockito + Testcontainers)
#   2. Genere le rapport de couverture JaCoCo (backend/target/site/jacoco/index.html)
#   3. Lance les 50 tests frontend (Jest)
#
# COMMENT L'UTILISER :
#   ./run-tests.sh
#
# PREREQUIS :
#   - Java 21 installe via SDKMAN (~/.sdkman/)
#   - Node 20 installe via nvm (~/.nvm/)
#   - Docker lance (pour Testcontainers qui demarre MySQL automatiquement)
# =============================================================================

echo "=========================================="
echo "   LANCEMENT DES TESTS - EtuBibliotheque"
echo "=========================================="

# dirname "$0" = chemin du dossier ou se trouve ce script
# Permet de trouver les dossiers backend/ et frontend/ peu importe
# depuis quel endroit on lance le script
ROOT="$(dirname "$0")"

# =============================================================================
# PARTIE 1 : TESTS BACKEND
# =============================================================================
echo ""
echo ">>> [1/2] Tests backend (JUnit + Mockito + Testcontainers)..."
echo ""

# SDKMAN : gestionnaire de versions Java installe sur cette machine
# "source" charge SDKMAN dans le shell courant (necesaire avant sdk use)
# "> /dev/null 2>&1" masque les messages de chargement (pas utiles ici)
source ~/.sdkman/bin/sdkman-init.sh > /dev/null 2>&1

# sdk use : active Java 21 dans ce shell uniquement
# Sans ca, le shell utiliserait le Java par defaut (Java 17 du systeme)
sdk use java 21.0.5-tem > /dev/null 2>&1

cd "$ROOT/backend"

# JAVA_HOME et PATH : variables d'environnement qui indiquent a Maven
# quel Java utiliser pour compiler et executer les tests
#
# ./mvnw test : lance tous les tests avec Maven Wrapper (pas besoin d'installer Maven)
#   - Tests unitaires : JUnit 5 + MockitoExtension (pas de Spring, rapides)
#   - Tests d'integration : SpringBootTest + Testcontainers
#     -> Testcontainers demarre automatiquement un container MySQL 8.0 via Docker
#     -> Les tests font de vraies requetes HTTP via MockMvc
#     -> Le container s'arrete apres les tests
#
# "| grep -E ..." : filtre la sortie pour n'afficher que les lignes importantes
#   - "Tests run:" = resultat de chaque suite de tests
#   - "BUILD SUCCESS/FAILURE" = resultat global
JAVA_HOME=~/.sdkman/candidates/java/21.0.5-tem \
PATH=~/.sdkman/candidates/java/21.0.5-tem/bin:$PATH \
./mvnw test 2>&1 | grep -E "Tests run:|BUILD SUCCESS|BUILD FAILURE|ERROR"

# =============================================================================
# GENERATION DU RAPPORT JACOCO
# =============================================================================
echo ""
echo ">>> Rapport JaCoCo en cours de generation..."

# JaCoCo : outil de mesure de couverture de code Java
# "jacoco:report" lit le fichier jacoco.exec produit par les tests
# et genere un rapport HTML lisible dans un navigateur
# Seuil minimum configure dans pom.xml : 80% sur lignes, methodes, classes
JAVA_HOME=~/.sdkman/candidates/java/21.0.5-tem \
PATH=~/.sdkman/candidates/java/21.0.5-tem/bin:$PATH \
./mvnw jacoco:report -q 2>&1

echo "    Rapport disponible : backend/target/site/jacoco/index.html"

# =============================================================================
# PARTIE 2 : TESTS FRONTEND
# =============================================================================
echo ""
echo ">>> [2/2] Tests frontend (Jest)..."
echo ""

# nvm : gestionnaire de versions Node.js (comme SDKMAN mais pour Node)
# "source" charge nvm dans le shell courant
source ~/.nvm/nvm.sh > /dev/null 2>&1

# nvm use 20 : active Node.js 20 (Angular 19 necessite Node >= 18)
nvm use 20 > /dev/null 2>&1

cd "$ROOT/frontend"

# npm test : lance Jest via la configuration dans jest.config.js
#   - "--watchAll=false" : mode CI (une seule execution, pas de mode interactif)
#   - Les services HTTP sont moques avec HttpTestingController (pas de vrai serveur)
#   - Les composants Angular sont testes en isolation avec TestBed
#
# Seuils configures dans jest.config.js :
#   statements: 80%, branches: 80%, functions: 80%, lines: 80%
#
# "| grep -E ..." : affiche uniquement le resume final (suites, tests, couverture)
npm test -- --watchAll=false 2>&1 | grep -E "Tests:|Test Suites:|PASS|FAIL|ERROR|coverage"

echo ""
echo "=========================================="
echo "   TERMINE"
echo "=========================================="
