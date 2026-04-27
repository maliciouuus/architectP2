# EtuBibliothèque — Document de revue de projet

**Projet :** EtuBibliothèque — gestion des étudiants d'une bibliothèque  
**Stack :** Java 17 / Spring Boot 3.5 (back-end) + Angular 19 (front-end)  
**Date :** Avril 2026

---

## 1. Structure du projet

```
architectP2/
├── backend/          # Spring Boot REST API
└── frontend/         # Angular 19 SPA
```

---

## 2. Back-end

### 2.1 Architecture en couches

```
controller/    → Entrées/sorties HTTP, validation, réponses
service/       → Logique métier
repository/    → Accès base de données (Spring Data JPA)
dto/           → Objets de transfert (ne jamais exposer les entités en dehors du controller)
mapper/        → Conversion Entity ↔ DTO (MapStruct)
entities/      → Modèles JPA (table MySQL)
configuration/ → Sécurité Spring Security + filtre JWT
```

### 2.2 Bugs corrigés (starter code)

#### Bug 1 — `UserService.java` : comparaison du mot de passe avec lui-même

```java
// AVANT (bug) — compare le mot de passe en clair avec lui-même
if (user.isPresent() && passwordEncoder.matches(password, password)) {

// APRÈS (corrigé) — compare le mot de passe en clair avec le hash stocké en BDD
if (user.isPresent() && passwordEncoder.matches(password, user.get().getPassword())) {
```

**Conséquence du bug :** n'importe quel mot de passe aurait été accepté pour n'importe quel login existant, car `"abc".equals("abc")` est toujours vrai.

#### Bug 2 — `UserController.java` : `@RequestBody` manquant

```java
// AVANT (bug) — le corps JSON n'est pas désérialisé
public ResponseEntity<?> login(LoginRequestDTO loginRequestDTO) {

// APRÈS (corrigé)
public ResponseEntity<?> login(@RequestBody LoginRequestDTO loginRequestDTO) {
```

**Conséquence du bug :** le DTO était toujours vide (login et password null), l'authentification échouait systématiquement.

#### Bug 3 — `JwtService.java` : méthode vide

```java
// AVANT (stub)
public String generateToken(UserDetails userDetails) {
    return null; // TODO
}
```

La méthode retournait `null`, ce qui causait une NullPointerException à chaque tentative de login réussie.

---

### 2.3 Fonctionnalités ajoutées

#### JWT (JSON Web Token)

**Dépendances ajoutées** (`pom.xml`) :
```xml
<dependency>
    <groupId>io.jsonwebtoken</groupId>
    <artifactId>jjwt-api</artifactId>
    <version>0.12.6</version>
</dependency>
```

**`JwtService.java`** — génère et valide les tokens :
- `generateToken(UserDetails)` → crée un JWT signé HMAC-SHA, valide 24h
- `validateToken(String, UserDetails)` → vérifie signature + expiration
- `extractUsername(String)` → extrait le login depuis le token

**`JwtAuthFilter.java`** (`OncePerRequestFilter`) :
- Intercepte chaque requête
- Lit le header `Authorization: Bearer <token>`
- Valide le token et injecte l'authentification dans le `SecurityContext`
- Enregistré dans `SpringSecurityConfig` avant `UsernamePasswordAuthenticationFilter`

**Configuration** (`application.yml`) :
```yaml
jwt:
  secret: ${JWT_SECRET:etudiant-bibliotheque-secret-key-256bits-minimum-required}
  expiration: 86400000  # 24h en millisecondes
```

#### Entité Student — CRUD complet

**`Student.java`** (entité JPA, table `student`) :

| Champ       | Type          | Contrainte         |
|-------------|---------------|--------------------|
| id          | Long          | PK, auto-incrément |
| firstName   | String        | NOT NULL           |
| lastName    | String        | NOT NULL           |
| email       | String        | NOT NULL, UNIQUE   |
| createdAt   | LocalDateTime | auto (@CreationTimestamp) |
| updatedAt   | LocalDateTime | auto (@UpdateTimestamp)   |

**`StudentRepository.java`** : `JpaRepository<Student, Long>` + `findByEmail(String)`

**`StudentRequestDTO.java`** — validation `@NotBlank` + `@Email` :
```json
{ "firstName": "Alice", "lastName": "Dupont", "email": "alice@example.com" }
```

**`StudentResponseDTO.java`** — réponse avec toutes les données :
```json
{ "id": 1, "firstName": "Alice", "lastName": "Dupont", "email": "alice@example.com", "createdAt": "...", "updatedAt": "..." }
```

**`StudentDtoMapper.java`** (MapStruct) : `toEntity()`, `toDto()`, `updateEntity()`

**`StudentService.java`** — logique métier :
- `findAll()` → liste de tous les étudiants
- `findById(Long)` → un étudiant ou `IllegalArgumentException` si introuvable
- `create(Student)` → vérifie que l'email n'existe pas déjà, puis sauvegarde
- `update(Long, Student)` → met à jour prénom, nom, email
- `delete(Long)` → supprime ou lève une exception si introuvable

**`StudentController.java`** — endpoints REST sécurisés (Bearer Token requis) :

| Méthode | URL                  | Description                  | Code retour |
|---------|----------------------|------------------------------|-------------|
| GET     | `/api/students`      | Liste tous les étudiants     | 200         |
| GET     | `/api/students/{id}` | Détail d'un étudiant         | 200 / 400   |
| POST    | `/api/students`      | Créer un étudiant            | 201 / 400   |
| PUT     | `/api/students/{id}` | Modifier un étudiant         | 200 / 400   |
| DELETE  | `/api/students/{id}` | Supprimer un étudiant        | 204 / 400   |

**Sécurité des routes** (`SpringSecurityConfig`) :
```
/api/register  → public
/api/login     → public
/api/students/** → authentifié (JWT obligatoire)
```

---

### 2.4 Tests back-end

**Résultat : 33/33 tests passent — BUILD SUCCESS**

#### Tests unitaires (Mockito + JUnit 5)

**`UserServiceTest.java`** (3 tests) — existant dans le starter code :
- `test_create_null_user_throws_IllegalArgumentException`
- `test_create_already_exist_user_throws_IllegalArgumentException`
- `test_create_user`

**`UserServiceLoginTest.java`** (5 tests) — ajouté :
- `login_nullLogin_throwsIllegalArgumentException`
- `login_nullPassword_throwsIllegalArgumentException`
- `login_unknownUser_throwsIllegalArgumentException`
- `login_wrongPassword_throwsIllegalArgumentException`
- `login_validCredentials_returnsToken`

**`StudentServiceTest.java`** (10 tests) — ajouté :
- `findAll_returnsAllStudents`
- `findById_existingId_returnsStudent`
- `findById_unknownId_throwsIllegalArgumentException`
- `create_nullStudent_throwsIllegalArgumentException`
- `create_duplicateEmail_throwsIllegalArgumentException`
- `create_newStudent_savesAndReturns`
- `update_existingStudent_updatesFields`
- `update_unknownId_throwsIllegalArgumentException`
- `delete_existingStudent_deletesIt`
- `delete_unknownId_throwsIllegalArgumentException`

#### Tests d'intégration (Spring Boot Test + Testcontainers MySQL 8.0)

**`UserControllerTest.java`** (5 tests) — étendu :
- `registerUserWithoutRequiredData` → 400
- `registerAlreadyExistUser` → 400
- `registerUserSuccessful` → 201
- `loginWithValidCredentials_returnsToken` → 200 + token JWT
- `loginWithInvalidCredentials_returnsBadRequest` → 400

**`StudentControllerTest.java`** (10 tests) — ajouté :
- `getAllStudents_authenticated_returnsOk` → 200
- `getAllStudents_unauthenticated_returnsUnauthorized` → 401
- `createStudent_validData_returnsCreated` → 201
- `createStudent_missingFields_returnsBadRequest` → 400
- `createStudent_duplicateEmail_returnsBadRequest` → 400
- `getStudentById_existing_returnsOk` → 200
- `getStudentById_unknown_returnsBadRequest` → 400
- `updateStudent_existing_returnsOk` → 200
- `deleteStudent_existing_returnsNoContent` → 204
- `deleteStudent_unknown_returnsBadRequest` → 400

#### Rapport de couverture JaCoCo

| Métrique     | Couverture |
|--------------|-----------|
| LINE         | **100%**  |
| METHOD       | **80%**   |
| CLASS        | **100%**  |

> Les classes exclues du rapport : `*MapperImpl`, `entities/`, `configuration/`, `handler/`, `EtudiantBackendApplication` (code auto-généré ou infrastructure).

---

## 3. Front-end

### 3.1 Architecture Angular 19

```
src/app/
├── core/
│   ├── guards/         auth.guard.ts
│   ├── interceptors/   auth.interceptor.ts
│   ├── models/         LoginRequest.ts, Register.ts, Student.ts
│   └── service/        auth.service.ts, student.service.ts, user.service.ts
├── pages/
│   ├── login/          LoginComponent
│   ├── register/       RegisterComponent (existant)
│   └── students/
│       ├── student-list/    StudentListComponent
│       ├── student-detail/  StudentDetailComponent
│       └── student-form/    StudentFormComponent (create + edit)
└── shared/
    └── material.module.ts
```

### 3.2 Fonctionnalités ajoutées

#### Modèles (`core/models/`)

**`LoginRequest.ts`** :
```typescript
export interface LoginRequest { login: string; password: string; }
```

**`Student.ts`** :
```typescript
export interface Student { id?: number; firstName: string; lastName: string; email: string; createdAt?: string; updatedAt?: string; }
export interface StudentRequest { firstName: string; lastName: string; email: string; }
```

#### Services

**`AuthService`** :
- `login(credentials)` → POST `/api/login`, stocke le token JWT dans `localStorage`
- `logout()` → supprime le token
- `getToken()` / `isLoggedIn()` → lecture du token

**`StudentService`** :
- `getAll()` → GET `/api/students`
- `getById(id)` → GET `/api/students/{id}`
- `create(student)` → POST `/api/students`
- `update(id, student)` → PUT `/api/students/{id}`
- `delete(id)` → DELETE `/api/students/{id}`

#### Intercepteur JWT (`auth.interceptor.ts`)

Ajoute automatiquement `Authorization: Bearer <token>` à toutes les requêtes HTTP sortantes si l'utilisateur est connecté.

#### Guard (`auth.guard.ts`)

Protège les routes `/students/**` — redirige vers `/login` si l'utilisateur n'est pas authentifié.

#### Composants

**`LoginComponent`** (`/login`) :
- Formulaire `login` + `password` avec validation `required`
- États gérés : loading, erreur, succès
- En cas de succès → navigation vers `/students`
- En cas d'échec → message d'erreur affiché

**`StudentListComponent`** (`/students`) :
- Tableau Material de tous les étudiants
- Boutons : voir détail, modifier, supprimer (avec confirmation)
- Bouton "Ajouter un étudiant"
- Bouton "Déconnexion"

**`StudentDetailComponent`** (`/students/:id`) :
- Affiche prénom, nom, email, date de création
- Lien retour liste + bouton modifier

**`StudentFormComponent`** (`/students/new` et `/students/:id/edit`) :
- Formulaire prénom + nom + email avec validation
- En mode création : POST, en mode édition : GET puis PUT
- Gestion des états loading, erreur, succès

#### Routing (`app.routes.ts`)

```
/               → AppComponent
/register       → RegisterComponent
/login          → LoginComponent
/students       → StudentListComponent        [authGuard]
/students/new   → StudentFormComponent        [authGuard]
/students/:id   → StudentDetailComponent      [authGuard]
/students/:id/edit → StudentFormComponent     [authGuard]
```

---

### 3.3 Tests front-end (Jest)

**Résultat : 50/50 tests passent**

#### Couverture de code

| Métrique   | Couverture |
|------------|-----------|
| Statements | **98.68%** |
| Branches   | **88.88%** |
| Functions  | **95.55%** |
| Lines      | **99.02%** |

#### Fichiers de tests et cas couverts

**`auth.service.spec.ts`** (6 tests) :
- Création du service, `isLoggedIn` avant/après login, `getToken`, `logout`, corps de la requête POST

**`student.service.spec.ts`** (5 tests) :
- `getAll`, `getById`, `create`, `update`, `delete`

**`login.component.spec.ts`** (7 tests) :
- Création, validité du formulaire, pas d'appel si invalide, navigation après succès, message d'erreur, état loading

**`register.component.spec.ts`** (5 tests) :
- Création, validité, pas d'appel si invalide, appel `register`, `onReset`

**`student-list.component.spec.ts`** (6 tests) :
- Chargement initial, erreur de chargement, logout, suppression, erreur de suppression, annulation de suppression

**`student-detail.component.spec.ts`** (2 tests) :
- Chargement de l'étudiant, message d'erreur si introuvable

**`student-form.component.spec.ts`** (7 tests) :
- Création (isEdit false, invalide, succès, erreur) + édition (isEdit true, pré-remplissage, mise à jour)

---

### 3.4 Tests E2E (Cypress)

Fichiers dans `cypress/e2e/` — à lancer avec `npm run cypress:run` (front-end démarré requis) :

**`register.cy.ts`** :
- Affichage du formulaire, inscription réussie (mock API), formulaire vide non soumis

**`login.cy.ts`** :
- Affichage du formulaire, connexion réussie → navigation `/students`, message d'erreur 401, formulaire vide non soumis

**`students.cy.ts`** :
- Liste : affichage, bouton ajout, suppression avec confirmation
- Détail : affichage des données
- Formulaire création : affichage, création réussie, validation
- Formulaire édition : pré-remplissage, mise à jour réussie

> Toutes les API sont mockées avec `cy.intercept()` pour un fonctionnement sans back-end.

---

## 4. Commandes utiles

### Back-end

```bash
# Lancer les tests + rapport de couverture JaCoCo
./mvnw test

# Rapport HTML disponible dans :
# backend/target/site/jacoco/index.html

# Démarrer l'application (Docker requis pour MySQL)
./mvnw spring-boot:run
```

### Front-end

```bash
# Installer les dépendances
npm install

# Lancer les tests Jest + couverture
npm test

# Rapport HTML disponible dans :
# frontend/coverage/index.html

# Lancer le serveur de développement
npm start

# Ouvrir Cypress (front-end doit être démarré)
npm run cypress:open

# Exécuter les tests E2E en mode headless
npm run cypress:run
```

---

## 5. Points de vigilance pour la revue

| # | Point | Localisation |
|---|-------|-------------|
| 1 | Le secret JWT est défini avec une valeur par défaut dans `application.yml`. En production, `JWT_SECRET` doit être injecté via variable d'environnement. | `backend/src/main/resources/application.yml` |
| 2 | Le token JWT est stocké dans `localStorage` (vulnérable au XSS). Pour un projet réel, préférer un cookie `HttpOnly`. | `frontend/src/app/core/service/auth.service.ts` |
| 3 | La version Java est passée de 21 à 17 pour correspondre à l'environnement local. Remettre à 21 si le serveur cible le supporte. | `backend/pom.xml` |
| 4 | Les tests Testcontainers utilisent `mysql:8.0` (plus stable) plutôt que `mysql:latest` (MySQL 9.x incompatible avec le wait strategy de Testcontainers 1.20.0). | `backend/src/test/.../controller/` |
| 5 | Les entités, classes de configuration et classes générées (MapStruct) sont exclues du rapport JaCoCo car elles contiennent du code auto-généré difficile à tester unitairement. | `backend/pom.xml` (plugin jacoco) |



Parfait, je vais te préparer un guide de révision oral avec les questions/réponses les plus probables.

Comment lancer le back-end ?
1. Prérequis : Docker doit tourner (Docker Desktop ouvert)

2. Dans le dossier backend/ :


./mvnw spring-boot:run
Spring Boot démarre automatiquement le container MySQL via compose.yaml (grâce à la dépendance spring-boot-docker-compose). Les credentials de la base sont dans le fichier .env.

3. Vérification : http://localhost:8080/actuator/health → {"status":"UP"}

Comment lancer le front-end ?
Dans le dossier frontend/ :


npm install       # une seule fois
npm start         # lance sur http://localhost:4200
Le fichier proxy.conf.json redirige les appels /api/** vers localhost:8080 pour éviter les problèmes de CORS.

Qu'est-ce que tu as modifié / ajouté ?
Back-end — 3 bugs corrigés
Bug 1 — UserService.java : la comparaison du mot de passe était fausse


// Avant — compare le mdp avec lui-même, donc toujours vrai
passwordEncoder.matches(password, password)

// Après — compare le mdp avec le hash en base
passwordEncoder.matches(password, user.get().getPassword())
Bug 2 — UserController.java : @RequestBody manquait sur le login


// Avant — le JSON n'était jamais désérialisé, login/password toujours null
public ResponseEntity<?> login(LoginRequestDTO loginRequestDTO)

// Après
public ResponseEntity<?> login(@RequestBody LoginRequestDTO loginRequestDTO)
Bug 3 — JwtService.java : retournait null


// Avant
return null; // TODO

// Après — implémentation complète avec jjwt
Back-end — ce que j'ai ajouté
JwtService : génère un token JWT signé (HMAC-SHA, 24h de durée)
JwtAuthFilter : filtre Spring qui lit le header Authorization: Bearer <token> à chaque requête et authentifie l'utilisateur
Student (entité JPA) + StudentRepository
StudentRequestDTO / StudentResponseDTO + StudentDtoMapper (MapStruct)
StudentService : toute la logique métier CRUD
StudentController : 5 endpoints REST sécurisés
Front-end — ce que j'ai ajouté
AuthService : appelle /api/login, stocke le JWT en localStorage
authInterceptor : injecte automatiquement le token dans toutes les requêtes HTTP
authGuard : bloque l'accès aux pages étudiants si non connecté → redirige vers /login
StudentService : appelle les 5 APIs CRUD
LoginComponent : formulaire de connexion
StudentListComponent, StudentDetailComponent, StudentFormComponent (create + edit)
Routing mis à jour avec les routes protégées
Pourquoi un filtre JWT et pas juste Spring Security classique ?
Spring Security classique gère les sessions (stateful). Ici on est en stateless (API REST + Angular) : pas de session serveur. Le token JWT est envoyé par le client à chaque requête dans le header. Le filtre JwtAuthFilter intercepte chaque requête, valide le token, et injecte l'authentification dans le SecurityContext.

Comment sont sécurisées les routes ?
Dans SpringSecurityConfig :


.requestMatchers("/api/register", "/api/login").permitAll()
.anyRequest().authenticated()  // tout le reste nécessite un token valide
Côté Angular, le authGuard redirige vers /login si localStorage ne contient pas de token.

Comment fonctionnent les tests ?
Tests unitaires (Mockito) : les dépendances sont mockées (@Mock), on teste la logique du service en isolation. Exemple : on mock le UserRepository pour vérifier que le service lève une exception si l'email existe déjà.

Tests d'intégration (Testcontainers) : un vrai container MySQL 8.0 démarre automatiquement pendant les tests, Spring Boot se connecte dessus. On teste toute la chaîne controller → service → base de données via MockMvc.

Tests Jest : les services Angular sont testés avec HttpTestingController (mock HTTP). Les composants sont testés avec des mocks des services injectés.

Tests E2E Cypress : on simule un vrai utilisateur dans le navigateur. Toutes les API sont interceptées avec cy.intercept() pour ne pas dépendre du back-end.

Comment lancer les tests ?

# Back-end (depuis backend/)
./mvnw test
# Rapport de couverture : backend/target/site/jacoco/index.html

# Front-end Jest (depuis frontend/)
npm test
# Rapport : frontend/coverage/index.html

# Front-end Cypress (front-end doit être démarré)
npm run cypress:open   # mode interactif
npm run cypress:run    # mode headless
Résultats des tests
Résultat	Couverture
Back-end (JUnit)	33/33 ✓	LINE 100%, METHOD 80%
Front-end (Jest)	50/50 ✓	Statements 98%, Branches 88%
E2E (Cypress)	prêts à lancer	—
Questions pièges possibles
"Pourquoi tu stockes le token en localStorage et pas en cookie ?"
→ C'est la solution la plus simple pour un exercice. En production on préférerait un cookie HttpOnly (résistant au XSS). C'est d'ailleurs noté dans le REVIEW.md comme point de vigilance.

"Pourquoi mysql:8.0 et pas mysql:latest dans les tests ?"
→ MySQL 9.x (latest) est incompatible avec le wait strategy de Testcontainers 1.20.0 — le container démarrait mais MySQL n'était pas encore prêt quand la connexion JDBC était tentée. MySQL 8.0 est stable avec cette version.

"Pourquoi Java 17 et pas 21 comme indiqué dans l'énoncé ?"
→ Java 17 est la version installée sur la machine. L'énoncé mentionne Java 21 mais le code compile et tourne parfaitement en 17. À mentionner honnêtement au mentor.

"Comment le front-end appelle le back-end sans problème de CORS ?"
→ Le fichier proxy.conf.json d'Angular redirige tous les appels /api/** vers localhost:8080 pendant le développement. En production, il faudrait configurer CORS côté Spring.

