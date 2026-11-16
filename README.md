# AbsenceManager

Application Flutter multiplateforme de gestion des absences, réalisée à partir
du cahier des charges du projet. Le backend est **Supabase** (PostgreSQL, Auth
et Storage).

## Fonctionnalités

- **Administrateur** : tableau de bord, semestres, classes, matières,
  enseignants, étudiants, affectations enseignant/classe/matière, emploi du
  temps et rapports (CSV + PDF).
- **Enseignant** : séances du jour, emploi du temps de ses classes, appel
  (présent/absent), affichage des retards annoncés, traitement des
  justificatifs, statistiques.
- **Étudiant** : séances du jour, emploi du temps de sa classe, annonce de
  retard, situation et historique des absences, soumission de justificatifs,
  notifications.

Les séances sont générées automatiquement à partir de l'emploi du temps et des
dates du semestre. Les seuils d'absences, décisions de justificatifs, retards
et absences créent des notifications automatiquement.

## 1. Prérequis

- Flutter SDK récent (`flutter --version`)
- Un projet Supabase
- Pour le bureau Windows : Visual Studio avec la charge de travail
  « Développement Desktop en C++ ».

## 2. Configuration Supabase

### 2.1 Créer les tables, triggers et politiques RLS

1. Ouvrir le projet Supabase.
2. Aller dans **SQL Editor**.
3. Copier tout le contenu de [`supabase/schema.sql`](supabase/schema.sql).
4. Exécuter le script.

Le script crée :

- toutes les tables et contraintes du cahier des charges ;
- les index ;
- le trigger `handle_new_user` qui crée automatiquement le profil à
  l'inscription ;
- les triggers de notifications (absence, seuil, retard, justificatif) ;
- les politiques **RLS** par rôle ;
- le bucket **privé** `justificatifs` et ses politiques Storage.

### 2.2 Paramètres d'authentification

Dans **Authentication > Providers > Email** :

- laissez l'inscription (sign up) **activée** : l'application l'utilise
  uniquement depuis l'espace administrateur pour créer les comptes ;
- désactivez la **confirmation par email** pour que les comptes créés par
  l'administrateur soient utilisables immédiatement (ou confirmez-les
  manuellement dans **Authentication > Users**).

### 2.3 Créer le premier administrateur

L'application ne permet pas de s'inscrire librement : les comptes sont créés
par l'administrateur. Il faut donc créer le premier compte manuellement.

1. **Authentication > Users > Add user** : saisir un email et un mot de passe.
2. Dans **SQL Editor**, exécuter :

```sql
update public.profiles
set role = 'admin'
where email = 'votre.email@exemple.com';
```

Ce compte peut ensuite se connecter à l'application et créer les enseignants et
les étudiants depuis l'interface.

### 2.4 Clé publique

La clé publishable est déjà renseignée dans
[`lib/core/supabase_config.dart`](lib/core/supabase_config.dart). Pour utiliser
un autre projet, remplacer la valeur ou lancer :

```bash
flutter run --dart-define=SUPABASE_URL=https://votre-projet.supabase.co \
            --dart-define=SUPABASE_PUBLISHABLE_KEY=votre_cle_publishable
```

La clé `service_role` ne doit **jamais** être utilisée dans l'application.

## 3. Lancer l'application

```bash
flutter pub get
flutter run
```

Pour le Web :

```bash
flutter run -d chrome
```

Pour compiler :

```bash
flutter build web
flutter build apk
flutter build windows   # nécessite Visual Studio C++
```

## 4. Prise en main rapide

1. Se connecter avec le compte administrateur.
2. Créer un semestre puis l'activer (un seul semestre actif à la fois).
3. Créer les classes et les matières (avec leur seuil d'absences).
4. Créer les comptes enseignants et étudiants.
5. Affecter chaque enseignant à une classe et une matière pour le semestre.
6. Dans **Emploi du temps**, sélectionner la classe, puis ajouter les créneaux.
   Les séances du semestre sont générées immédiatement.
7. Se connecter avec un enseignant pour faire l'appel.
8. Se connecter avec un étudiant pour annoncer un retard ou déposer un
   justificatif.

## 5. Structure du projet

```
lib/
  app.dart                 Application Material 3 + localisation FR
  main.dart                Initialisation Supabase
  core/                    Configuration, thème, constantes, utilitaires
  models/                  Modèles de données
  services/                Accès Supabase (auth, école, planning, présence…)
  widgets/                 Composants partagés
  screens/
    auth/                  Connexion, AuthGate, configuration
    shared/                Profil, notifications, ouverture de fichiers
    admin/                 Écrans administrateur
    teacher/               Écrans enseignant
    student/               Écrans étudiant
supabase/
  schema.sql               Schéma complet, RLS, triggers et Storage
```

## 6. Sécurité

- RLS activé sur toutes les tables métier.
- Un étudiant ne voit que ses propres présences, absences, justificatifs et
  l'emploi du temps de sa classe.
- Un enseignant ne voit que ses affectations, séances, présences et
  justificatifs associés.
- Seul l'administrateur peut gérer les référentiels, les affectations,
  l'emploi du temps et les séances.
- Un étudiant ne peut pas modifier son rôle ni s'attribuer un justificatif
  accepté (triggers de protection).
- Les pièces jointes sont stockées dans un bucket privé et consultées par URL
  signée temporaire.

## 7. Vérification

```bash
flutter analyze
flutter test
```

## 8. Dépannage : « je ne peux pas me connecter »

### Vérifier le compte et son profil

Remplacer `ADMIN_EMAIL` puis exécuter dans **SQL Editor** :

```sql
select u.id,
       u.email,
       u.email_confirmed_at,
       p.role,
       p.nom,
       p.prenom
from auth.users u
left join public.profiles p on p.id = u.id
where lower(u.email) = lower('ADMIN_EMAIL');
```

Trois cas possibles :

1. **`email_confirmed_at` est `null`** : le compte n'a jamais été confirmé.
   C'est le cas des comptes créés depuis l'application quand la confirmation
   par email est encore activée. Confirmer le compte dans
   **Authentication > Users** (menu du compte > *Confirm email*) ou exécuter :

   ```sql
   update auth.users
   set email_confirmed_at = now()
   where lower(email) = lower('ADMIN_EMAIL')
     and email_confirmed_at is null;
   ```

2. **La ligne `profiles` est absente** (`role` à `null`) : le trigger
   `handle_new_user` n'existait pas encore lors de la création du compte.
   Réparer les profils manquants :

   ```sql
   insert into public.profiles (id, nom, prenom, email, role)
   select u.id,
          coalesce(u.raw_user_meta_data ->> 'nom', ''),
          coalesce(u.raw_user_meta_data ->> 'prenom', ''),
          coalesce(u.email, ''),
          'etudiant'
   from auth.users u
   left join public.profiles p on p.id = u.id
   where p.id is null
   on conflict (id) do nothing;
   ```

   Puis attribuer le rôle administrateur :

   ```sql
   update public.profiles
   set role = 'admin'
   where lower(email) = lower('ADMIN_EMAIL');
   ```

   Enfin, vérifier que `schema.sql` a bien été exécuté en entier pour que le
   trigger reste installé pour les prochains comptes.

3. **Le compte est confirmé et le rôle vaut `admin`** : l'erreur vient alors
   du couple email / mot de passe. Utiliser le bouton de réinitialisation dans
   **Authentication > Users** pour définir un nouveau mot de passe.

> Important : désactiver la confirmation par email ne confirme pas
> rétroactivement les comptes existants. Il faut aussi confirmer le compte
> concerné (point 1).

## 9. Dépannage : compte créé avec le mauvais rôle ou sans fiche

Les comptes sont désormais créés par la fonction SQL `admin_create_user`
(fin de `supabase/schema.sql`). **Si cette fonction n'existe pas encore dans
votre projet, l'application affiche un message explicite** : exécuter la fin
de `schema.sql` dans **SQL Editor** corrige le problème.

Un compte peut aussi exister dans **Authentication > Users** sans ligne dans
`profiles`, `enseignants` ou `etudiants` : c'est le cas des comptes créés
avant cette correction. L'application signale ces comptes au lieu
d'enregistrer silencieusement le rôle par défaut ; les réparer ou les
supprimer (voir plus bas) est nécessaire.

Identifier les comptes incomplets :

```sql
-- Comptes Auth sans profil
select u.id, u.email, u.created_at
from auth.users u
left join public.profiles p on p.id = u.id
where p.id is null;

-- Profils sans fiche enseignant ou étudiant
select p.email, p.role
from public.profiles p
left join public.enseignants e on e.profile_id = p.id
left join public.etudiants s on s.profile_id = p.id
where (p.role = 'enseignant' and e.id is null)
   or (p.role = 'etudiant' and s.id is null);
```

Corriger un rôle enregistré à tort :

```sql
update public.profiles
set role = 'enseignant'
where lower(email) = lower('EMAIL');
```

Puis créer la fiche manquante (adapter les valeurs) :

```sql
insert into public.enseignants (profile_id)
select id from public.profiles where lower(email) = lower('EMAIL');

insert into public.etudiants (profile_id, numero_etudiant, classe_id)
select id, 'NUM-001', (select id from public.classes order by nom limit 1)
from public.profiles where lower(email) = lower('EMAIL');
```

Si un compte a été créé par erreur, le supprimer dans
**Authentication > Users** : la ligne `profiles` et la fiche associée sont
supprimées en cascade et l'adresse email redevient disponible.
