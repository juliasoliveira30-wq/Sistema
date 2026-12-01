-- Vita Clínica Veterinária | Supabase / PostgreSQL
-- Execute no SQL Editor do seu projeto. CPF é cifrado com pgcrypto e chave no Vault.
create extension if not exists pgcrypto with schema extensions;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

-- Chave aleatória, criada uma única vez e mantida no Vault do Supabase.
do $$ begin
  if not exists(select 1 from vault.decrypted_secrets where name='vita_cpf_key') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'vita_cpf_key','Chave AES para CPF da Vita');
  end if;
  if not exists(select 1 from vault.decrypted_secrets where name='vita_cpf_hmac_key') then
    perform vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'vita_cpf_hmac_key','Chave HMAC para deduplicação de CPF da Vita');
  end if;
end $$;

create table if not exists public.usuarios (
  id uuid primary key default gen_random_uuid(),
  nome text not null check(length(trim(nome)) between 2 and 140),
  email text not null unique,
  auth_user_id uuid unique references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);
-- Migrations for projects that already have the four base tables.
alter table public.usuarios add column if not exists auth_user_id uuid references auth.users(id) on delete cascade;
create unique index if not exists usuarios_auth_user_id_uidx on public.usuarios(auth_user_id);
create table if not exists public.tutores (
  id uuid primary key default gen_random_uuid(),
  nome text not null check(length(trim(nome)) between 2 and 140),
  cpf text not null,
  cpf_hash text not null unique,
  telefone text not null,
  email text,
  endereco text,
  created_at timestamptz not null default now()
);
alter table public.tutores add column if not exists cpf text;
alter table public.tutores add column if not exists cpf_hash text;
create unique index if not exists tutores_cpf_hash_uidx on public.tutores(cpf_hash) where cpf_hash is not null;
create table if not exists public.pets (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  especie text not null,
  raca text,
  data_nascimento date,
  sexo text check(sexo is null or sexo in ('Macho','Fêmea','Não informado')),
  tutor_id uuid not null references public.tutores(id) on delete restrict,
  created_at timestamptz not null default now()
);
create table if not exists public.agendamentos (
  id uuid primary key default gen_random_uuid(),
  data_agendamento date not null,
  horario time not null,
  tutor_id uuid not null references public.tutores(id) on delete restrict,
  pet_id uuid not null references public.pets(id) on delete restrict,
  motivo text not null,
  observacoes text,
  status text not null default 'Agendado' check(status in ('Agendado','Confirmado','Concluído','Cancelado')),
  created_at timestamptz not null default now()
);
-- Impede vincular a consulta a um tutor diferente do responsável pelo pet.
create or replace function private.validate_appointment_pet_owner() returns trigger language plpgsql security definer set search_path='' as $$
declare owner_id uuid; begin
 select p.tutor_id into owner_id from public.pets p where p.id=new.pet_id;
 if owner_id is null or owner_id<>new.tutor_id then raise exception 'O pet deve pertencer ao tutor selecionado.' using errcode='23514'; end if;
 return new;
end $$;
drop trigger if exists appointment_pet_owner_ck on public.agendamentos;
create trigger appointment_pet_owner_ck before insert or update of pet_id,tutor_id on public.agendamentos for each row execute function private.validate_appointment_pet_owner();

create or replace function private.cpf_key() returns text language sql security definer set search_path='' as $$
 select decrypted_secret from vault.decrypted_secrets where name='vita_cpf_key' limit 1
$$;
revoke all on function private.cpf_key() from public, anon, authenticated;
create or replace function private.cpf_hmac_key() returns text language sql security definer set search_path='' as $$
 select decrypted_secret from vault.decrypted_secrets where name='vita_cpf_hmac_key' limit 1
$$;
revoke all on function private.cpf_hmac_key() from public, anon, authenticated;
create or replace function private.encrypt_tutor_cpf() returns trigger language plpgsql security definer set search_path='' as $$
declare clean text; begin
 clean := regexp_replace(coalesce(new.cpf,''),'\D','','g');
 if length(clean)<>11 then raise exception 'CPF deve conter 11 dígitos.' using errcode='22023'; end if;
 new.cpf_hash := encode(extensions.hmac(clean,private.cpf_hmac_key(),'sha256'),'hex');
 if tg_op='INSERT' or new.cpf is distinct from old.cpf then
   new.cpf := encode(extensions.pgp_sym_encrypt(clean,private.cpf_key(),'cipher-algo=aes256,compress-algo=0'),'base64');
 end if;
 return new;
end $$;
drop trigger if exists tutors_encrypt_cpf on public.tutores;
create trigger tutors_encrypt_cpf before insert or update of cpf on public.tutores for each row execute function private.encrypt_tutor_cpf();

create or replace function private.ensure_user_profile() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.usuarios(auth_user_id,nome,email)
 values(new.id,coalesce(nullif(new.raw_user_meta_data->>'nome',''),split_part(new.email,'@',1)),new.email)
 on conflict(email) do update set auth_user_id=excluded.auth_user_id,nome=excluded.nome;
 return new;
end $$;
-- Remove o gatilho de perfil anterior para evitar dois inserts para o mesmo e-mail.
drop trigger if exists trigger_criar_perfil_usuario on auth.users;
drop trigger if exists on_auth_user_created_vita on auth.users;
create trigger on_auth_user_created_vita after insert on auth.users for each row execute function private.ensure_user_profile();

-- Exige que cada usuário de clínica faça login. CPF cifrado é removido do payload de leitura.
create or replace function public.search_tutores(search_term text default '') returns table(id uuid,nome text,telefone text,email text,endereco text,created_at timestamptz)
language sql stable security invoker set search_path=public as $$
 select t.id,t.nome,t.telefone,t.email,t.endereco,t.created_at from public.tutores t
 where auth.uid() is not null and (search_term is null or search_term='' or t.nome ilike '%'||search_term||'%' or t.email ilike '%'||search_term||'%' or t.telefone ilike '%'||search_term||'%') order by t.nome
$$;

alter table public.usuarios enable row level security;
alter table public.tutores enable row level security;
alter table public.pets enable row level security;
alter table public.agendamentos enable row level security;
-- Remove permissive policies left by earlier iterations before installing the intended RLS rules.
do $$ declare p record; begin
 for p in select policyname,tablename from pg_policies where schemaname='public' and tablename in ('usuarios','tutores','pets','agendamentos') loop
  execute format('drop policy if exists %I on public.%I',p.policyname,p.tablename);
 end loop;
end $$;
drop policy if exists usuarios_read_self on public.usuarios;
create policy usuarios_read_self on public.usuarios for select to authenticated using(auth_user_id=auth.uid());
drop policy if exists tutor_staff_all on public.tutores;
create policy tutor_staff_all on public.tutores for all to authenticated using(true) with check(true);
drop policy if exists pets_staff_all on public.pets;
create policy pets_staff_all on public.pets for all to authenticated using(true) with check(true);
drop policy if exists agenda_staff_all on public.agendamentos;
create policy agenda_staff_all on public.agendamentos for all to authenticated using(true) with check(true);
grant select on public.usuarios to authenticated;
grant select,insert,update,delete on public.tutores,public.pets,public.agendamentos to authenticated;
grant execute on function public.search_tutores(text) to authenticated;
revoke all on public.tutores from anon;

-- Registros de demonstração, sem CPF real. O trigger cifra os CPFs fictícios ao inserir.
insert into public.usuarios(id,nome,email) values
 ('10000000-0000-4000-8000-000000000001','Marina Costa','marina@demo.vita'),
 ('10000000-0000-4000-8000-000000000002','Rafael Souza','rafael@demo.vita'),
 ('10000000-0000-4000-8000-000000000003','Camila Lima','camila@demo.vita') on conflict(id) do nothing;
insert into public.tutores(id,nome,cpf,telefone,email,endereco) values
 ('20000000-0000-4000-8000-000000000001','Ana Martins','52998224725','(11) 99911-2233','ana.demo@example.com','Rua das Flores, 120'),
 ('20000000-0000-4000-8000-000000000002','Bruno Almeida','11144477735','(11) 99822-3344','bruno.demo@example.com','Av. Central, 45'),
 ('20000000-0000-4000-8000-000000000003','Carla Nogueira','93541134780','(11) 99733-4455','carla.demo@example.com','Rua do Parque, 8') on conflict(id) do nothing;
insert into public.pets(id,nome,especie,raca,data_nascimento,sexo,tutor_id) values
 ('30000000-0000-4000-8000-000000000001','Pipoca','Cão','SRD','2021-03-12','Fêmea','20000000-0000-4000-8000-000000000001'),
 ('30000000-0000-4000-8000-000000000002','Bento','Gato','Siamês','2020-08-21','Macho','20000000-0000-4000-8000-000000000002'),
 ('30000000-0000-4000-8000-000000000003','Amora','Cão','Poodle','2022-01-09','Fêmea','20000000-0000-4000-8000-000000000003') on conflict(id) do nothing;
insert into public.agendamentos(id,data_agendamento,horario,tutor_id,pet_id,motivo,observacoes,status) values
 ('40000000-0000-4000-8000-000000000001',current_date+1,'09:00','20000000-0000-4000-8000-000000000001','30000000-0000-4000-8000-000000000001','Consulta de rotina','Levar carteira de vacinação','Agendado'),
 ('40000000-0000-4000-8000-000000000002',current_date+2,'10:30','20000000-0000-4000-8000-000000000002','30000000-0000-4000-8000-000000000002','Avaliação dermatológica',null,'Confirmado'),
 ('40000000-0000-4000-8000-000000000003',current_date+3,'14:00','20000000-0000-4000-8000-000000000003','30000000-0000-4000-8000-000000000003','Vacinação','Dose anual','Agendado') on conflict(id) do nothing;
