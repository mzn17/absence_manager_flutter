-- =============================================================================
-- AbsenceManager — schéma Supabase / PostgreSQL
-- À exécuter dans Supabase > SQL Editor (une seule fois, puis en cas de mise à jour).
-- =============================================================================

create extension if not exists pgcrypto;

-- -----------------------------------------------------------------------------
-- 1. Tables
-- -----------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  nom text not null default '',
  prenom text not null default '',
  email text not null default '',
  role text not null default 'etudiant'
    check (role in ('admin', 'enseignant', 'etudiant')),
  date_creation timestamptz not null default now()
);

create table if not exists public.classes (
  id uuid primary key default gen_random_uuid(),
  nom text not null,
  niveau text not null default '',
  date_creation timestamptz not null default now(),
  unique (nom, niveau)
);

create table if not exists public.matieres (
  id uuid primary key default gen_random_uuid(),
  nom text not null unique,
  seuil_absences integer not null default 3 check (seuil_absences > 0),
  date_creation timestamptz not null default now()
);

create table if not exists public.semestres (
  id uuid primary key default gen_random_uuid(),
  libelle text not null,
  annee_universitaire text not null,
  date_debut date not null,
  date_fin date not null,
  statut text not null default 'prepare'
    check (statut in ('prepare', 'actif', 'cloture')),
  date_creation timestamptz not null default now(),
  check (date_fin >= date_debut)
);

create table if not exists public.enseignants (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles (id) on delete cascade,
  date_creation timestamptz not null default now()
);

create table if not exists public.etudiants (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles (id) on delete cascade,
  numero_etudiant text not null unique,
  classe_id uuid references public.classes (id) on delete set null,
  date_creation timestamptz not null default now()
);

create table if not exists public.affectations_enseignement (
  id uuid primary key default gen_random_uuid(),
  semestre_id uuid not null references public.semestres (id) on delete cascade,
  enseignant_id uuid not null references public.enseignants (id) on delete cascade,
  classe_id uuid not null references public.classes (id) on delete cascade,
  matiere_id uuid not null references public.matieres (id) on delete cascade,
  active boolean not null default true,
  date_creation timestamptz not null default now(),
  unique (semestre_id, enseignant_id, classe_id, matiere_id)
);

create table if not exists public.emploi_du_temps (
  id uuid primary key default gen_random_uuid(),
  affectation_id uuid not null references public.affectations_enseignement (id) on delete cascade,
  jour_semaine smallint not null check (jour_semaine between 1 and 7),
  heure_debut time not null,
  heure_fin time not null,
  active boolean not null default true,
  date_creation timestamptz not null default now(),
  check (heure_fin > heure_debut)
);

create table if not exists public.seances (
  id uuid primary key default gen_random_uuid(),
  affectation_id uuid not null references public.affectations_enseignement (id) on delete cascade,
  creneau_id uuid not null references public.emploi_du_temps (id) on delete cascade,
  date_seance date not null,
  heure_debut time not null,
  heure_fin time not null,
  statut text not null default 'planifiee'
    check (statut in ('planifiee', 'close')),
  date_creation timestamptz not null default now(),
  unique (creneau_id, date_seance),
  check (heure_fin > heure_debut)
);

create table if not exists public.presences (
  id uuid primary key default gen_random_uuid(),
  seance_id uuid not null references public.seances (id) on delete cascade,
  etudiant_id uuid not null references public.etudiants (id) on delete cascade,
  statut text not null default 'present'
    check (statut in ('present', 'absent')),
  date_enregistrement timestamptz not null default now(),
  unique (seance_id, etudiant_id)
);

create table if not exists public.annonces_retard (
  id uuid primary key default gen_random_uuid(),
  seance_id uuid not null references public.seances (id) on delete cascade,
  etudiant_id uuid not null references public.etudiants (id) on delete cascade,
  date_annonce timestamptz not null default now(),
  unique (seance_id, etudiant_id)
);

create table if not exists public.justificatifs (
  id uuid primary key default gen_random_uuid(),
  presence_id uuid not null unique references public.presences (id) on delete cascade,
  motif text not null,
  fichier_url text,
  statut text not null default 'en_attente'
    check (statut in ('en_attente', 'accepte', 'refuse')),
  commentaire text,
  traite_par uuid references public.profiles (id) on delete set null,
  date_soumission timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  utilisateur_id uuid not null references public.profiles (id) on delete cascade,
  titre text not null,
  message text not null,
  lu boolean not null default false,
  date_creation timestamptz not null default now()
);

create table if not exists public.historique (
  id uuid primary key default gen_random_uuid(),
  utilisateur_id uuid references public.profiles (id) on delete set null,
  action text not null,
  details text,
  date_action timestamptz not null default now()
);

-- Index utiles aux filtres et aux jointures de l'application.
create index if not exists idx_etudiants_classe on public.etudiants (classe_id);
create index if not exists idx_affectations_semestre on public.affectations_enseignement (semestre_id);
create index if not exists idx_affectations_classe on public.affectations_enseignement (classe_id);
create index if not exists idx_affectations_enseignant on public.affectations_enseignement (enseignant_id);
create index if not exists idx_creneaux_affectation on public.emploi_du_temps (affectation_id);
create index if not exists idx_seances_affectation on public.seances (affectation_id);
create index if not exists idx_seances_date on public.seances (date_seance);
create index if not exists idx_presences_seance on public.presences (seance_id);
create index if not exists idx_presences_etudiant on public.presences (etudiant_id);
create index if not exists idx_annonces_seance on public.annonces_retard (seance_id);
create index if not exists idx_justificatifs_presence on public.justificatifs (presence_id);
create index if not exists idx_notifications_utilisateur on public.notifications (utilisateur_id, lu);
create index if not exists idx_historique_date on public.historique (date_action desc);

-- -----------------------------------------------------------------------------
-- 2. Fonctions utilitaires (SECURITY DEFINER pour éviter la récursion RLS)
-- -----------------------------------------------------------------------------

create or replace function public.current_role_name()
returns text
language sql
stable
security definer
set search_path = public
as $$
  select role from public.profiles where id = auth.uid();
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'admin'
  );
$$;

create or replace function public.is_teacher()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid() and role = 'enseignant'
  );
$$;

create or replace function public.current_enseignant_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select id from public.enseignants where profile_id = auth.uid();
$$;

create or replace function public.current_etudiant_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select id from public.etudiants where profile_id = auth.uid();
$$;

create or replace function public.teaches_classe(p_classe_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.affectations_enseignement a
    join public.enseignants e on e.id = a.enseignant_id
    where e.profile_id = auth.uid() and a.classe_id = p_classe_id
  );
$$;

create or replace function public.teaches_seance(p_seance_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.seances s
    join public.affectations_enseignement a on a.id = s.affectation_id
    join public.enseignants e on e.id = a.enseignant_id
    where s.id = p_seance_id and e.profile_id = auth.uid()
  );
$$;

create or replace function public.student_owns_presence(p_presence_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.presences p
    join public.etudiants e on e.id = p.etudiant_id
    where p.id = p_presence_id and e.profile_id = auth.uid()
  );
$$;

create or replace function public.teaches_presence(p_presence_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.presences p
    join public.seances s on s.id = p.seance_id
    join public.affectations_enseignement a on a.id = s.affectation_id
    join public.enseignants e on e.id = a.enseignant_id
    where p.id = p_presence_id and e.profile_id = auth.uid()
  );
$$;

create or replace function public.can_view_profile(p_profile_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.profiles target
    where target.id = p_profile_id
      and (
        target.id = auth.uid()
        -- Un étudiant peut voir les enseignants qui interviennent dans sa classe.
        or (
          target.role = 'enseignant'
          and exists (
            select 1
            from public.enseignants ens
            join public.affectations_enseignement a on a.enseignant_id = ens.id
            join public.etudiants me on me.classe_id = a.classe_id
            where ens.profile_id = target.id and me.profile_id = auth.uid()
          )
        )
        -- Un enseignant peut voir les étudiants de ses classes.
        or (
          target.role = 'etudiant'
          and exists (
            select 1
            from public.etudiants st
            join public.affectations_enseignement a on a.classe_id = st.classe_id
            join public.enseignants ens on ens.id = a.enseignant_id
            where st.profile_id = target.id and ens.profile_id = auth.uid()
          )
        )
      )
  );
$$;

-- -----------------------------------------------------------------------------
-- 3. Création automatique du profil à l'inscription (Supabase Auth)
-- -----------------------------------------------------------------------------

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, nom, prenom, email, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'nom', ''),
    coalesce(new.raw_user_meta_data ->> 'prenom', ''),
    coalesce(new.email, ''),
    'etudiant'
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Un utilisateur ne peut pas changer son propre rôle.
create or replace function public.protect_profile_role()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.role is distinct from old.role
     and auth.uid() is not null
     and not public.is_admin() then
    raise exception 'Seul un administrateur peut modifier le rôle d''un compte.';
  end if;
  return new;
end;
$$;

drop trigger if exists protect_profile_role on public.profiles;
create trigger protect_profile_role
  before update on public.profiles
  for each row execute function public.protect_profile_role();

-- Un étudiant ne peut pas s'auto-attribuer un statut de justificatif.
create or replace function public.protect_justificatif_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if public.is_admin() or public.teaches_presence(old.presence_id) then
    return new;
  end if;
  if public.student_owns_presence(old.presence_id) then
    if new.statut is distinct from 'en_attente' or new.traite_par is not null then
      raise exception 'Un étudiant peut seulement soumettre un justificatif en attente.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists protect_justificatif_status on public.justificatifs;
create trigger protect_justificatif_status
  before update on public.justificatifs
  for each row execute function public.protect_justificatif_status();

-- -----------------------------------------------------------------------------
-- 4. Notifications automatiques
-- -----------------------------------------------------------------------------

create or replace function public.notify_justificatif_submitted()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_teacher_profile uuid;
  v_student_name text;
  v_matiere text;
begin
  select ens.profile_id,
         trim(coalesce(pf.prenom, '') || ' ' || coalesce(pf.nom, '')),
         mt.nom
    into v_teacher_profile, v_student_name, v_matiere
  from public.presences p
  join public.etudiants e on e.id = p.etudiant_id
  join public.profiles pf on pf.id = e.profile_id
  join public.seances s on s.id = p.seance_id
  join public.affectations_enseignement a on a.id = s.affectation_id
  join public.enseignants ens on ens.id = a.enseignant_id
  join public.matieres mt on mt.id = a.matiere_id
  where p.id = new.presence_id;

  if v_teacher_profile is not null then
    insert into public.notifications (utilisateur_id, titre, message)
    values (
      v_teacher_profile,
      'Nouveau justificatif',
      coalesce(nullif(v_student_name, ''), 'Un étudiant')
        || ' a soumis un justificatif pour '
        || coalesce(v_matiere, 'une séance') || '.'
    );
  end if;
  return new;
end;
$$;

drop trigger if exists notify_justificatif_submitted on public.justificatifs;
create trigger notify_justificatif_submitted
  after insert on public.justificatifs
  for each row execute function public.notify_justificatif_submitted();

create or replace function public.notify_justificatif_decision()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_student_profile uuid;
  v_matiere text;
  v_label text;
begin
  if new.statut = old.statut or new.statut not in ('accepte', 'refuse') then
    return new;
  end if;

  select e.profile_id, mt.nom
    into v_student_profile, v_matiere
  from public.presences p
  join public.etudiants e on e.id = p.etudiant_id
  join public.seances s on s.id = p.seance_id
  join public.affectations_enseignement a on a.id = s.affectation_id
  join public.matieres mt on mt.id = a.matiere_id
  where p.id = new.presence_id;

  if v_student_profile is not null then
    v_label := case new.statut when 'accepte' then 'accepté' else 'refusé' end;
    insert into public.notifications (utilisateur_id, titre, message)
    values (
      v_student_profile,
      'Justificatif ' || v_label,
      'Votre justificatif pour ' || coalesce(v_matiere, 'une séance')
        || ' a été ' || v_label || '.'
        || coalesce(' Commentaire : ' || nullif(new.commentaire, ''), '')
    );
  end if;
  return new;
end;
$$;

drop trigger if exists notify_justificatif_decision on public.justificatifs;
create trigger notify_justificatif_decision
  after update on public.justificatifs
  for each row execute function public.notify_justificatif_decision();

create or replace function public.notify_absence()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_student_profile uuid;
  v_teacher_profile uuid;
  v_matiere text;
  v_matiere_id uuid;
  v_semestre_id uuid;
  v_seuil integer;
  v_count integer;
  v_date date;
begin
  if new.statut <> 'absent' then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.statut = 'absent' then
    return new;
  end if;

  select e.profile_id, ens.profile_id, mt.nom, mt.id, mt.seuil_absences,
         a.semestre_id, s.date_seance
    into v_student_profile, v_teacher_profile, v_matiere, v_matiere_id,
         v_seuil, v_semestre_id, v_date
  from public.presences p
  join public.etudiants e on e.id = p.etudiant_id
  join public.seances s on s.id = p.seance_id
  join public.affectations_enseignement a on a.id = s.affectation_id
  join public.matieres mt on mt.id = a.matiere_id
  join public.enseignants ens on ens.id = a.enseignant_id
  where p.id = new.id;

  if v_student_profile is not null then
    insert into public.notifications (utilisateur_id, titre, message)
    values (
      v_student_profile,
      'Absence enregistrée',
      'Votre absence en ' || coalesce(v_matiere, 'cours')
        || ' du ' || to_char(v_date, 'DD/MM/YYYY') || ' a été enregistrée.'
    );
  end if;

  if v_matiere_id is not null then
    select count(*)
      into v_count
    from public.presences p
    join public.seances s on s.id = p.seance_id
    join public.affectations_enseignement a on a.id = s.affectation_id
    where p.etudiant_id = new.etudiant_id
      and p.statut = 'absent'
      and a.matiere_id = v_matiere_id
      and a.semestre_id = v_semestre_id;

    if v_count = v_seuil then
      if v_student_profile is not null then
        insert into public.notifications (utilisateur_id, titre, message)
        values (
          v_student_profile,
          'Seuil d''absences atteint',
          'Vous avez atteint le seuil de ' || v_seuil
            || ' absence(s) en ' || coalesce(v_matiere, 'cette matière') || '.'
        );
      end if;
      if v_teacher_profile is not null then
        insert into public.notifications (utilisateur_id, titre, message)
        values (
          v_teacher_profile,
          'Seuil d''absences atteint',
          'Un étudiant a atteint le seuil de ' || v_seuil
            || ' absence(s) en ' || coalesce(v_matiere, 'cette matière') || '.'
        );
      end if;
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists notify_absence on public.presences;
create trigger notify_absence
  after insert or update on public.presences
  for each row execute function public.notify_absence();

create or replace function public.notify_delay()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_teacher_profile uuid;
  v_student_name text;
  v_matiere text;
  v_date date;
begin
  select ens.profile_id,
         trim(coalesce(pf.prenom, '') || ' ' || coalesce(pf.nom, '')),
         mt.nom,
         s.date_seance
    into v_teacher_profile, v_student_name, v_matiere, v_date
  from public.seances s
  join public.affectations_enseignement a on a.id = s.affectation_id
  join public.enseignants ens on ens.id = a.enseignant_id
  join public.matieres mt on mt.id = a.matiere_id
  join public.etudiants e on e.id = new.etudiant_id
  join public.profiles pf on pf.id = e.profile_id
  where s.id = new.seance_id;

  if v_teacher_profile is not null then
    insert into public.notifications (utilisateur_id, titre, message)
    values (
      v_teacher_profile,
      'Retard annoncé',
      coalesce(nullif(v_student_name, ''), 'Un étudiant')
        || ' a annoncé son retard pour ' || coalesce(v_matiere, 'une séance')
        || ' du ' || to_char(v_date, 'DD/MM/YYYY') || '.'
    );
  end if;
  return new;
end;
$$;

drop trigger if exists notify_delay on public.annonces_retard;
create trigger notify_delay
  after insert on public.annonces_retard
  for each row execute function public.notify_delay();

-- -----------------------------------------------------------------------------
-- 5. Row Level Security
-- -----------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.classes enable row level security;
alter table public.matieres enable row level security;
alter table public.semestres enable row level security;
alter table public.enseignants enable row level security;
alter table public.etudiants enable row level security;
alter table public.affectations_enseignement enable row level security;
alter table public.emploi_du_temps enable row level security;
alter table public.seances enable row level security;
alter table public.presences enable row level security;
alter table public.annonces_retard enable row level security;
alter table public.justificatifs enable row level security;
alter table public.notifications enable row level security;
alter table public.historique enable row level security;

-- profiles --------------------------------------------------------------------
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles
  for select to authenticated
  using (id = auth.uid() or public.is_admin() or public.can_view_profile(id));

drop policy if exists profiles_insert on public.profiles;
create policy profiles_insert on public.profiles
  for insert to authenticated
  with check (public.is_admin());

drop policy if exists profiles_update on public.profiles;
create policy profiles_update on public.profiles
  for update to authenticated
  using (id = auth.uid() or public.is_admin())
  with check (id = auth.uid() or public.is_admin());

drop policy if exists profiles_delete on public.profiles;
create policy profiles_delete on public.profiles
  for delete to authenticated
  using (public.is_admin());

-- Référentiels ----------------------------------------------------------------
drop policy if exists classes_select on public.classes;
create policy classes_select on public.classes
  for select to authenticated using (true);

drop policy if exists classes_write on public.classes;
create policy classes_write on public.classes
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists matieres_select on public.matieres;
create policy matieres_select on public.matieres
  for select to authenticated using (true);

drop policy if exists matieres_write on public.matieres;
create policy matieres_write on public.matieres
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists semestres_select on public.semestres;
create policy semestres_select on public.semestres
  for select to authenticated using (true);

drop policy if exists semestres_write on public.semestres;
create policy semestres_write on public.semestres
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- enseignants -----------------------------------------------------------------
drop policy if exists enseignants_select on public.enseignants;
create policy enseignants_select on public.enseignants
  for select to authenticated using (true);

drop policy if exists enseignants_write on public.enseignants;
create policy enseignants_write on public.enseignants
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- etudiants -------------------------------------------------------------------
drop policy if exists etudiants_select on public.etudiants;
create policy etudiants_select on public.etudiants
  for select to authenticated
  using (
    public.is_admin()
    or profile_id = auth.uid()
    or public.teaches_classe(classe_id)
  );

drop policy if exists etudiants_write on public.etudiants;
create policy etudiants_write on public.etudiants
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- affectations ----------------------------------------------------------------
drop policy if exists affectations_select on public.affectations_enseignement;
create policy affectations_select on public.affectations_enseignement
  for select to authenticated
  using (
    public.is_admin()
    or enseignant_id = public.current_enseignant_id()
    or exists (
      select 1 from public.etudiants e
      where e.profile_id = auth.uid()
        and e.classe_id = affectations_enseignement.classe_id
    )
  );

drop policy if exists affectations_write on public.affectations_enseignement;
create policy affectations_write on public.affectations_enseignement
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- emploi du temps -------------------------------------------------------------
drop policy if exists creneaux_select on public.emploi_du_temps;
create policy creneaux_select on public.emploi_du_temps
  for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1 from public.affectations_enseignement a
      where a.id = emploi_du_temps.affectation_id
        and (
          a.enseignant_id = public.current_enseignant_id()
          or exists (
            select 1 from public.etudiants e
            where e.profile_id = auth.uid()
              and e.classe_id = a.classe_id
          )
        )
    )
  );

drop policy if exists creneaux_write on public.emploi_du_temps;
create policy creneaux_write on public.emploi_du_temps
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- seances ---------------------------------------------------------------------
drop policy if exists seances_select on public.seances;
create policy seances_select on public.seances
  for select to authenticated
  using (
    public.is_admin()
    or exists (
      select 1 from public.affectations_enseignement a
      where a.id = seances.affectation_id
        and (
          a.enseignant_id = public.current_enseignant_id()
          or exists (
            select 1 from public.etudiants e
            where e.profile_id = auth.uid()
              and e.classe_id = a.classe_id
          )
        )
    )
  );

drop policy if exists seances_insert on public.seances;
create policy seances_insert on public.seances
  for insert to authenticated
  with check (public.is_admin());

drop policy if exists seances_update on public.seances;
create policy seances_update on public.seances
  for update to authenticated
  using (public.is_admin() or public.teaches_seance(id))
  with check (public.is_admin() or public.teaches_seance(id));

drop policy if exists seances_delete on public.seances;
create policy seances_delete on public.seances
  for delete to authenticated
  using (public.is_admin());

-- presences -------------------------------------------------------------------
drop policy if exists presences_select on public.presences;
create policy presences_select on public.presences
  for select to authenticated
  using (
    public.is_admin()
    or public.teaches_seance(seance_id)
    or etudiant_id = public.current_etudiant_id()
  );

drop policy if exists presences_insert on public.presences;
create policy presences_insert on public.presences
  for insert to authenticated
  with check (public.is_admin() or public.teaches_seance(seance_id));

drop policy if exists presences_update on public.presences;
create policy presences_update on public.presences
  for update to authenticated
  using (public.is_admin() or public.teaches_seance(seance_id))
  with check (public.is_admin() or public.teaches_seance(seance_id));

drop policy if exists presences_delete on public.presences;
create policy presences_delete on public.presences
  for delete to authenticated
  using (public.is_admin());

-- annonces de retard ----------------------------------------------------------
drop policy if exists annonces_select on public.annonces_retard;
create policy annonces_select on public.annonces_retard
  for select to authenticated
  using (
    public.is_admin()
    or public.teaches_seance(seance_id)
    or etudiant_id = public.current_etudiant_id()
  );

drop policy if exists annonces_insert on public.annonces_retard;
create policy annonces_insert on public.annonces_retard
  for insert to authenticated
  with check (
    etudiant_id = public.current_etudiant_id()
    and exists (
      select 1
      from public.seances s
      join public.affectations_enseignement a on a.id = s.affectation_id
      join public.etudiants e on e.classe_id = a.classe_id
      where s.id = annonces_retard.seance_id
        and e.profile_id = auth.uid()
        and s.statut <> 'close'
    )
  );

drop policy if exists annonces_delete on public.annonces_retard;
create policy annonces_delete on public.annonces_retard
  for delete to authenticated
  using (public.is_admin());

-- justificatifs ---------------------------------------------------------------
drop policy if exists justificatifs_select on public.justificatifs;
create policy justificatifs_select on public.justificatifs
  for select to authenticated
  using (
    public.is_admin()
    or public.teaches_presence(presence_id)
    or public.student_owns_presence(presence_id)
  );

drop policy if exists justificatifs_insert on public.justificatifs;
create policy justificatifs_insert on public.justificatifs
  for insert to authenticated
  with check (
    public.is_admin()
    or (
      public.student_owns_presence(presence_id)
      and statut = 'en_attente'
      and traite_par is null
      and exists (
        select 1 from public.presences p
        where p.id = justificatifs.presence_id and p.statut = 'absent'
      )
    )
  );

drop policy if exists justificatifs_update on public.justificatifs;
create policy justificatifs_update on public.justificatifs
  for update to authenticated
  using (
    public.is_admin()
    or public.teaches_presence(presence_id)
    or public.student_owns_presence(presence_id)
  )
  with check (
    public.is_admin()
    or public.teaches_presence(presence_id)
    or public.student_owns_presence(presence_id)
  );

drop policy if exists justificatifs_delete on public.justificatifs;
create policy justificatifs_delete on public.justificatifs
  for delete to authenticated
  using (public.is_admin());

-- notifications ---------------------------------------------------------------
drop policy if exists notifications_select on public.notifications;
create policy notifications_select on public.notifications
  for select to authenticated
  using (utilisateur_id = auth.uid() or public.is_admin());

drop policy if exists notifications_update on public.notifications;
create policy notifications_update on public.notifications
  for update to authenticated
  using (utilisateur_id = auth.uid() or public.is_admin())
  with check (utilisateur_id = auth.uid() or public.is_admin());

drop policy if exists notifications_delete on public.notifications;
create policy notifications_delete on public.notifications
  for delete to authenticated
  using (utilisateur_id = auth.uid() or public.is_admin());

-- historique ------------------------------------------------------------------
drop policy if exists historique_select on public.historique;
create policy historique_select on public.historique
  for select to authenticated
  using (public.is_admin());

drop policy if exists historique_insert on public.historique;
create policy historique_insert on public.historique
  for insert to authenticated
  with check (utilisateur_id = auth.uid());

drop policy if exists historique_delete on public.historique;
create policy historique_delete on public.historique
  for delete to authenticated
  using (public.is_admin());

-- -----------------------------------------------------------------------------
-- 6. Supabase Storage : bucket privé « justificatifs »
-- -----------------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('justificatifs', 'justificatifs', false)
on conflict (id) do nothing;

drop policy if exists justificatifs_storage_select on storage.objects;
create policy justificatifs_storage_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'justificatifs'
    and (
      coalesce((storage.foldername(name))[1], '') = auth.uid()::text
      or public.is_admin()
      or public.is_teacher()
    )
  );

drop policy if exists justificatifs_storage_insert on storage.objects;
create policy justificatifs_storage_insert on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'justificatifs'
    and coalesce((storage.foldername(name))[1], '') = auth.uid()::text
  );

drop policy if exists justificatifs_storage_update on storage.objects;
create policy justificatifs_storage_update on storage.objects
  for update to authenticated
  using (
    bucket_id = 'justificatifs'
    and coalesce((storage.foldername(name))[1], '') = auth.uid()::text
  )
  with check (
    bucket_id = 'justificatifs'
    and coalesce((storage.foldername(name))[1], '') = auth.uid()::text
  );

drop policy if exists justificatifs_storage_delete on storage.objects;
create policy justificatifs_storage_delete on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'justificatifs'
    and (
      coalesce((storage.foldername(name))[1], '') = auth.uid()::text
      or public.is_admin()
    )
  );

-- =============================================================================
-- Création d'un compte par l'administrateur (utilisée par l'application).
--
-- Le client ne peut pas appeler auth.signUp() : sur le web, Supabase diffuse
-- les événements d'authentification à tous les clients de la page, donc la
-- session du nouvel inscrit remplace celle de l'administrateur connecté.
-- Cette fonction crée l'utilisateur Auth et son profil en une seule
-- transaction, sans toucher à la session en cours. Elle est réservée aux
-- administrateurs et ne peut créer que des comptes étudiant ou enseignant.
-- =============================================================================

create extension if not exists pgcrypto with schema extensions;

create or replace function public.admin_create_user(
  p_email text,
  p_password text,
  p_nom text,
  p_prenom text,
  p_role text
)
returns jsonb
language plpgsql
security definer
set search_path = public, extensions
as $$
declare
  v_id uuid := gen_random_uuid();
  v_email text := lower(trim(p_email));
begin
  if not public.is_admin() then
    raise exception 'Seul un administrateur peut créer un compte.';
  end if;

  if p_role not in ('etudiant', 'enseignant') then
    raise exception 'Rôle invalide : %', p_role;
  end if;

  if v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise exception 'Adresse email invalide.';
  end if;

  if length(coalesce(p_password, '')) < 6 then
    raise exception 'Le mot de passe doit contenir au moins 6 caractères.';
  end if;

  if exists (select 1 from auth.users where lower(email) = v_email) then
    raise exception 'Un compte utilise déjà cette adresse email.';
  end if;

  insert into auth.users (
    id, instance_id, aud, role, email, encrypted_password,
    email_confirmed_at, created_at, updated_at,
    raw_app_meta_data, raw_user_meta_data,
    confirmation_token, recovery_token,
    email_change, email_change_token_new,
    phone_change, phone_change_token,
    reauthentication_token
  )
  values (
    v_id,
    '00000000-0000-0000-0000-000000000000',
    'authenticated',
    'authenticated',
    v_email,
    crypt(p_password, gen_salt('bf')),
    now(),
    now(),
    now(),
    jsonb_build_object('provider', 'email', 'providers', array['email']),
    jsonb_build_object('nom', trim(p_nom), 'prenom', trim(p_prenom)),
    '', '', '', '', '', '', ''
  );

  insert into auth.identities (
    id, user_id, provider_id, provider, identity_data,
    last_sign_in_at, created_at, updated_at
  )
  values (
    gen_random_uuid(),
    v_id,
    v_id::text,
    'email',
    jsonb_build_object(
      'sub', v_id::text,
      'email', v_email,
      'email_verified', true,
      'phone_verified', false
    ),
    now(),
    now(),
    now()
  );

  -- Le trigger handle_new_user a normalement déjà créé le profil : on le
  -- complète avec le rôle demandé.
  insert into public.profiles (id, nom, prenom, email, role)
  values (v_id, trim(p_nom), trim(p_prenom), v_email, p_role)
  on conflict (id) do update
    set nom = excluded.nom,
        prenom = excluded.prenom,
        email = excluded.email,
        role = excluded.role;

  return to_jsonb((select p from public.profiles p where p.id = v_id));
end;
$$;

revoke all on function
  public.admin_create_user(text, text, text, text, text) from public;
grant execute on function
  public.admin_create_user(text, text, text, text, text) to authenticated;

-- =============================================================================
-- Fin du schéma.
--
-- Premier administrateur :
--   1. Supabase > Authentication > Users > Add user (email + mot de passe).
--   2. Exécuter : update public.profiles set role = 'admin'
--                 where email = 'votre.email@exemple.com';
-- =============================================================================
