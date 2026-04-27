# EtuBibliothèque — Journal des modifications

---

## BACK-END

### Fichiers modifiés (existaient déjà dans le starter code)

---

#### `pom.xml`

**Pourquoi :** le projet n'avait aucune dépendance JWT, et le rapport de couverture n'était pas configuré.

**Changements :**
- Version Java passée de `21` à `17` (version installée sur la machine)
- Ajout de la propriété `<jjwt.version>0.12.6</jjwt.version>`
- Ajout des 3 dépendances JWT :
  ```xml
  io.jsonwebtoken:jjwt-api
  io.jsonwebtoken:jjwt-impl   (scope runtime)
  io.jsonwebtoken:jjwt-jackson (scope runtime)
  ```
- Ajout du plugin `jacoco-maven-plugin` pour générer le rapport de couverture avec les exclusions suivantes (code auto-généré ou infrastructure) :
  - `**/EtudiantBackendApplication.class`
  - `**/configuration/**`
  - `**/handler/**`
  - `**/entities/**`
  - `**/*MapperImpl.class`

---

#### `src/main/resources/application.yml`

**Pourquoi :** le secret JWT doit être configurable via variable d'environnement.

**Changements :**
```yaml
# Ajouté à la fin du fichier
jwt:
  secret: ${JWT_SECRET:etudiant-bibliotheque-secret-key-256bits-minimum-required}
  expiration: 86400000   # 24 heures en millisecondes
```

---

#### `src/main/java/.../service/UserService.java`

**Pourquoi :** 2 bugs dans la méthode `login()`.

**Bug 1 — comparaison du mot de passe avec lui-même :**
```java
// AVANT — compare password avec password (toujours vrai)
if (user.isPresent() && passwordEncoder.matches(password, password)) {
    UserDetails userDetails = org.springframework.security.core.userdetails.User.builder()
            .username(login).build();
    return jwtService.generateToken(userDetails);

// APRÈS — compare le mot de passe en clair avec le hash stocké en base
if (user.isPresent() && passwordEncoder.matches(password, user.get().getPassword())) {
    return jwtService.generateToken(user.get());
```

**Impact du bug :** n'importe quel mot de passe fonctionnait pour n'importe quel login existant. De plus, un `UserDetails` factice était construit sans mot de passe ni autorité, ce qui aurait posé des problèmes lors de la validation du token.

---

#### `src/main/java/.../controller/UserController.java`

**Pourquoi :** `@RequestBody` manquant sur le paramètre du endpoint `/api/login`.

```java
// AVANT — le JSON du corps HTTP n'est jamais désérialisé
public ResponseEntity<?> login(LoginRequestDTO loginRequestDTO) {

// APRÈS
public ResponseEntity<?> login(@RequestBody LoginRequestDTO loginRequestDTO) {
```

**Impact du bug :** `loginRequestDTO.getLogin()` et `loginRequestDTO.getPassword()` retournaient toujours `null`, rendant l'authentification impossible.

---

#### `src/main/java/.../service/JwtService.java`

**Pourquoi :** le corps de la méthode était un stub `return null`.

**Avant (starter code) :**
```java
public String generateToken(UserDetails userDetails) {
    return null; // TODO
}
```

**Après — implémentation complète :**
```java
@Value("${jwt.secret}")
private String secret;

@Value("${jwt.expiration}")
private long expiration;

public String generateToken(UserDetails userDetails) {
    return Jwts.builder()
            .subject(userDetails.getUsername())
            .issuedAt(new Date())
            .expiration(new Date(System.currentTimeMillis() + expiration))
            .signWith(getSigningKey())
            .compact();
}

// + méthodes ajoutées :
public String extractUsername(String token)
public boolean validateToken(String token, UserDetails userDetails)
private boolean isTokenExpired(String token)
private <T> T extractClaim(String token, Function<Claims, T> claimsResolver)
private SecretKey getSigningKey()
```

---

#### `src/main/java/.../configuration/security/SpringSecurityConfig.java`

**Pourquoi :** le filtre JWT était commenté et non branché.

**Changements :**
```java
// Import ajouté
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;

// Injection du filtre ajoutée
@Autowired
private JwtAuthFilter jwtAuthFilter;

// Ligne remplacée dans securityFilterChain() :
// AVANT (commenté)
// .addFilterBefore(authenticationFilter, UsernamePasswordAuthenticationFilter.class)

// APRÈS (actif)
.addFilterBefore(jwtAuthFilter, UsernamePasswordAuthenticationFilter.class)
```

---

#### `src/test/java/.../controller/UserControllerTest.java`

**Pourquoi :** seuls les tests de `/api/register` existaient, le endpoint `/api/login` n'était pas testé.

**Changements :**
- Import ajouté : `LoginRequestDTO`
- 2 nouveaux tests ajoutés :
  - `loginWithValidCredentials_returnsToken` → attend HTTP 200 + token JWT
  - `loginWithInvalidCredentials_returnsBadRequest` → attend HTTP 400

---

### Fichiers créés (n'existaient pas dans le starter code)

---

#### `lombok.config`

**Pourquoi :** demande à Lombok d'annoter le code généré avec `@Generated` pour que JaCoCo l'exclue automatiquement des rapports de couverture.

```properties
config.stopBubbling = true
lombok.addLombokGeneratedAnnotation = true
```

---

#### `src/main/java/.../configuration/security/JwtAuthFilter.java`

**Pourquoi :** filtre HTTP nécessaire pour valider le token JWT à chaque requête sécurisée.

**Ce qu'il fait :**
1. Lit le header `Authorization: Bearer <token>`
2. Extrait le username depuis le token via `JwtService`
3. Charge l'utilisateur via `CustomUserDetailService`
4. Valide le token (signature + expiration)
5. Injecte l'authentification dans le `SecurityContext` de Spring

---

#### `src/main/java/.../entities/Student.java`

Entité JPA mappée sur la table `student`.

| Champ     | Type          | Contrainte              |
|-----------|---------------|-------------------------|
| id        | Long          | PK, auto-incrément      |
| firstName | String        | NOT NULL                |
| lastName  | String        | NOT NULL                |
| email     | String        | NOT NULL, UNIQUE        |
| createdAt | LocalDateTime | @CreationTimestamp auto |
| updatedAt | LocalDateTime | @UpdateTimestamp auto   |

---

#### `src/main/java/.../repository/StudentRepository.java`

Interface Spring Data JPA.

```java
public interface StudentRepository extends JpaRepository<Student, Long> {
    Optional<Student> findByEmail(String email);
}
```

---

#### `src/main/java/.../dto/StudentRequestDTO.java`

DTO entrant (corps des requêtes POST et PUT).

```java
@NotBlank String firstName
@NotBlank String lastName
@NotBlank @Email String email
```

---

#### `src/main/java/.../dto/StudentResponseDTO.java`

DTO sortant (corps des réponses).

```java
Long id
String firstName
String lastName
String email
LocalDateTime createdAt
LocalDateTime updatedAt
```

---

#### `src/main/java/.../mapper/StudentDtoMapper.java`

Interface MapStruct générant automatiquement les conversions :
- `toEntity(StudentRequestDTO)` → `Student`
- `toDto(Student)` → `StudentResponseDTO`
- `updateEntity(StudentRequestDTO, @MappingTarget Student)` → mise à jour en place

---

#### `src/main/java/.../service/StudentService.java`

Logique métier CRUD :

| Méthode | Comportement |
|---------|-------------|
| `findAll()` | Retourne tous les étudiants |
| `findById(Long)` | Retourne l'étudiant ou lance `IllegalArgumentException` |
| `create(Student)` | Vérifie l'unicité de l'email, puis sauvegarde |
| `update(Long, Student)` | Charge l'existant, met à jour les champs, sauvegarde |
| `delete(Long)` | Charge l'existant, supprime |

---

#### `src/main/java/.../controller/StudentController.java`

Endpoints REST — toutes les routes nécessitent un Bearer Token valide.

| Méthode HTTP | URL                    | Action              | Code succès |
|-------------|------------------------|---------------------|-------------|
| GET         | `/api/students`        | Liste étudiants     | 200         |
| GET         | `/api/students/{id}`   | Détail étudiant     | 200         |
| POST        | `/api/students`        | Créer étudiant      | 201         |
| PUT         | `/api/students/{id}`   | Modifier étudiant   | 200         |
| DELETE      | `/api/students/{id}`   | Supprimer étudiant  | 204         |

---

#### `src/test/java/.../service/UserServiceLoginTest.java`

5 tests unitaires (Mockito) pour la méthode `UserService.login()` :
- Login null → `IllegalArgumentException`
- Password null → `IllegalArgumentException`
- Utilisateur inconnu → `IllegalArgumentException`
- Mauvais mot de passe → `IllegalArgumentException`
- Credentials valides → retourne un token JWT

---

#### `src/test/java/.../service/StudentServiceTest.java`

10 tests unitaires (Mockito) couvrant tous les cas de `StudentService` :
- `findAll`, `findById` (existant + inconnu)
- `create` (null, email dupliqué, succès)
- `update` (existant, id inconnu)
- `delete` (existant, id inconnu)

---

#### `src/test/java/.../controller/StudentControllerTest.java`

10 tests d'intégration (Spring Boot Test + Testcontainers MySQL 8.0) :
- GET liste sans token → 401
- GET liste avec token → 200
- POST valide → 201
- POST champs manquants → 400
- POST email dupliqué → 400
- GET par id existant → 200
- GET par id inconnu → 400
- PUT existant → 200
- DELETE existant → 204
- DELETE inconnu → 400

---

## FRONT-END

### Fichiers modifiés (existaient déjà dans le starter code)

---

#### `package.json`

**Changements :**
- Ajout de la dépendance `cypress: ^13.17.0`
- Ajout des scripts :
  ```json
  "test:coverage": "jest --coverage",
  "cypress:open": "cypress open",
  "cypress:run": "cypress run"
  ```

---

#### `jest.config.js`

**Changements :**
- Ajout des reporters : `text` et `lcov` (en plus de `html`)
- Ajout des seuils de couverture (80% minimum sur statements, branches, functions, lines)
- Ajout d'exclusions : `src/main.ts`, `src/app/app.config.ts`

---

#### `src/app/app.config.ts`

**Pourquoi :** enregistrer l'intercepteur JWT au niveau de l'application.

```typescript
// AVANT
provideHttpClient()

// APRÈS
provideHttpClient(withInterceptors([authInterceptor]))
```

---

#### `src/app/app.routes.ts`

**Pourquoi :** ajouter les nouvelles routes.

```typescript
// AVANT
{ path: '', component: AppComponent },
{ path: 'register', component: RegisterComponent }

// APRÈS — ajout de :
{ path: 'login', component: LoginComponent },
{
  path: 'students',
  canActivate: [authGuard],      // ← protégé par le guard
  children: [
    { path: '', component: StudentListComponent },
    { path: 'new', component: StudentFormComponent },
    { path: ':id', component: StudentDetailComponent },
    { path: ':id/edit', component: StudentFormComponent }
  ]
}
```

---

#### `src/app/shared/material.module.ts`

**Pourquoi :** `RouterModule` est nécessaire pour les directives `routerLink` dans les templates des nouveaux composants.

```typescript
// Import ajouté
import { RouterModule } from '@angular/router';

// Ajouté dans le tableau materialModules
RouterModule,
```

---

#### `src/app/pages/register/register.component.spec.ts`

**Pourquoi :** le test existant ne testait que la création du composant. La couverture était insuffisante.

**Tests ajoutés :**
- Formulaire invalide si vide
- Formulaire valide avec toutes les données
- `onSubmit()` ne fait pas d'appel si le formulaire est invalide
- `onSubmit()` appelle `register()` avec les bonnes données
- `onReset()` remet le formulaire à zéro
- `form` getter retourne les contrôles

---

### Fichiers créés (n'existaient pas dans le starter code)

---

#### `cypress.config.ts`

Configuration Cypress :
```typescript
e2e: {
  baseUrl: 'http://localhost:4200',
  specPattern: 'cypress/e2e/**/*.cy.ts'
}
```

---

#### `cypress/support/e2e.ts`

Fichier de support Cypress (requis par la config, vide pour ce projet).

---

#### `cypress/e2e/register.cy.ts`

3 tests E2E sur la page `/register` :
- Affichage du formulaire
- Inscription réussie (API mockée → 201)
- Formulaire vide non soumis

---

#### `cypress/e2e/login.cy.ts`

4 tests E2E sur la page `/login` :
- Affichage du formulaire
- Connexion réussie → navigation vers `/students`
- Message d'erreur si 401
- Formulaire vide non soumis

---

#### `cypress/e2e/students.cy.ts`

9 tests E2E sur les pages `/students` :
- Liste : affichage, bouton ajout, navigation, suppression avec confirmation
- Détail : affichage des données
- Formulaire création : affichage, validation, création réussie
- Formulaire édition : pré-remplissage, mise à jour réussie

---

#### `src/app/core/models/LoginRequest.ts`

```typescript
export interface LoginRequest {
  login: string;
  password: string;
}
```

---

#### `src/app/core/models/Student.ts`

```typescript
export interface Student {
  id?: number;
  firstName: string;
  lastName: string;
  email: string;
  createdAt?: string;
  updatedAt?: string;
}

export interface StudentRequest {
  firstName: string;
  lastName: string;
  email: string;
}
```

---

#### `src/app/core/service/auth.service.ts`

Service d'authentification :
- `login(credentials)` → POST `/api/login`, stocke le token dans `localStorage`
- `logout()` → supprime le token de `localStorage`
- `getToken()` → lit le token depuis `localStorage`
- `isLoggedIn()` → retourne `true` si un token existe

---

#### `src/app/core/service/auth.service.spec.ts`

6 tests unitaires (Jest + HttpTestingController) :
- Création du service
- `isLoggedIn()` avant et après login
- `getToken()` avant et après login
- `logout()` supprime le token
- Corps de la requête POST

---

#### `src/app/core/service/student.service.ts`

Service CRUD étudiants — 5 méthodes HTTP :
- `getAll()` → GET `/api/students`
- `getById(id)` → GET `/api/students/{id}`
- `create(student)` → POST `/api/students`
- `update(id, student)` → PUT `/api/students/{id}`
- `delete(id)` → DELETE `/api/students/{id}`

---

#### `src/app/core/service/student.service.spec.ts`

5 tests unitaires (Jest + HttpTestingController) — un par méthode.

---

#### `src/app/core/interceptors/auth.interceptor.ts`

`HttpInterceptorFn` Angular : ajoute automatiquement le header `Authorization: Bearer <token>` à toutes les requêtes sortantes si l'utilisateur est connecté.

---

#### `src/app/core/guards/auth.guard.ts`

`CanActivateFn` Angular : vérifie `AuthService.isLoggedIn()`. Si `false`, redirige vers `/login`.

---

#### `src/app/pages/login/login.component.ts` + `.html` + `.css` + `.spec.ts`

Composant de connexion avec :
- Formulaire réactif `login` + `password` (validation `required`)
- 3 états : `loading`, `errorMessage`, navigation après succès
- 7 tests unitaires Jest

---

#### `src/app/pages/students/student-list/student-list.component.ts` + `.html` + `.css` + `.spec.ts`

Composant liste des étudiants avec :
- Tableau Angular Material
- Actions : voir détail, modifier, supprimer (avec `confirm()`)
- Bouton "Ajouter un étudiant" + bouton "Déconnexion"
- 6 tests unitaires Jest

---

#### `src/app/pages/students/student-detail/student-detail.component.ts` + `.html` + `.css` + `.spec.ts`

Composant détail avec :
- Chargement par `id` depuis l'URL (`ActivatedRoute`)
- Gestion erreur si l'id n'existe pas
- 2 tests unitaires Jest

---

#### `src/app/pages/students/student-form/student-form.component.ts` + `.html` + `.css` + `.spec.ts`

Composant formulaire utilisé pour **créer** (`/students/new`) et **modifier** (`/students/:id/edit`) :
- Détecte le mode via la présence d'un `id` dans l'URL
- En mode édition : pré-charge les données via GET
- En mode création : POST, en mode édition : PUT
- 7 tests unitaires Jest (4 création + 3 édition)

---

## Résultats finaux

### Back-end
| Fichiers modifiés | Fichiers créés |
|-------------------|----------------|
| 6 | 12 |

**Tests : 33/33 — BUILD SUCCESS**

| Rapport JaCoCo | Valeur |
|----------------|--------|
| LINE           | 100%   |
| METHOD         | 80%    |
| CLASS          | 100%   |

### Front-end
| Fichiers modifiés | Fichiers créés |
|-------------------|----------------|
| 5 | 30 |

**Tests Jest : 50/50 — toutes les suites passent**

| Rapport Jest | Valeur |
|--------------|--------|
| Statements   | 98.68% |
| Branches     | 88.88% |
| Functions    | 95.55% |
| Lines        | 99.02% |
