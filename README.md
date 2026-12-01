# Vita — Sistema de gestão veterinária

Frontend React + TypeScript/Vite/Tailwind conectado ao Supabase Auth e Database. O código está em `sistema/`; SQL reprodutível em `saep_db.sql`; documentação técnica e DER acompanham a entrega.

## Configuração

1. No Supabase Dashboard do projeto, abra **SQL Editor**, cole `saep_db.sql` e execute como administrador.
2. Em **Authentication → Users**, crie usuários da equipe por convite ou senha. O trigger cria o perfil correspondente em `usuarios`. Não existe senha armazenada na tabela de aplicação.
3. O `.env.local` está preenchido com o Project URL e a chave publishable pública fornecidos para este projeto. Se o arquivo não estiver presente, copie `.env.example` e preencha as duas variáveis.
4. Execute `npm install` e `npm run dev` em `sistema/`.

As chaves públicas podem estar no frontend porque o acesso é controlado por Auth e RLS. Nunca coloque `service_role` no frontend. O SQL inicializa chaves aleatórias independentes no Supabase Vault para cifrar e deduplicar CPF; preserve o Vault e o backup das chaves para manter a possibilidade de recuperação dos dados.

## Publicar na Vercel

Importe o repositório na Vercel mantendo a raiz do repositório (`.`) como **Root Directory**. O `vercel.json` na raiz instala as dependências em `sistema/`, executa `npm --prefix sistema run build`, publica `sistema/dist` e configura o fallback das rotas da aplicação.

No painel da Vercel, adicione `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY` em **Settings → Environment Variables** para Preview e Production e faça um novo deploy. O arquivo `sistema/.env.local` é apenas para desenvolvimento local e não deve ser enviado ao GitHub. Nunca use a chave `service_role` no frontend nem nas variáveis `VITE_*`.

## Fotografias

As imagens locais em `sistema/public/images` são fotos gratuitas do Pexels: gato por [Gustavo Fring](https://www.pexels.com/photo/cat-at-the-veterinarian-6816859/) e cão por [Tima Miroshnichenko](https://www.pexels.com/photo/a-dog-at-the-clinic-6235650/).

## O que funciona

- Login e logout via Supabase Auth; navegação interna só aparece após sessão autenticada. A aplicação encerra a sessão após 8 horas.
- CRUD de tutores (busca por nome, telefone e e-mail), pets e agendamentos; edições são enviadas ao Supabase.
- Agendamentos ordenados por data/hora, com tutor e pet relacionados.
- CPF cifrado no banco pelo gatilho PostgreSQL e chave no Vault. CPF não é retornado nas consultas de listagem; duplicidade é impedida por HMAC único. Um gatilho valida também que o tutor do agendamento seja o responsável pelo pet.
- RLS restringe todas as operações da clínica a usuários autenticados.

## Demonstração

O SQL insere três linhas nas quatro tabelas, com identificadores fixos para ser reproduzível. São dados demonstrativos. As linhas de `usuarios` são amostras sem usuário de Auth associado; os usuários reais são criados pelo fluxo de Authentication. O script também adiciona as colunas de autenticação e criptografia que faltarem em projetos com as tabelas-base já criadas.



Usuário: julia.s.oliveira30@aluno.senai.br 
Senha: vita0112
