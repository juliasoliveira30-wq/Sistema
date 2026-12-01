# Vita — Sistema de gestão veterinária

## Identificação e objetivo
Aplicação web responsiva para apoiar a rotina administrativa de uma clínica veterinária. Centraliza tutores, animais e consultas com autenticação e persistência remota no Supabase.

## Problema atendido
Substitui controles manuais sujeitos à perda de consultas, cadastros duplicados e exposição de dados pessoais. A equipe encontra os dados relacionados e atualiza cadastros em um único ambiente.

## Requisitos funcionais
- RF01: autenticar e encerrar sessão pelo Supabase Auth, com mensagem em falha e expiração local após oito horas.
- RF02: apresentar dashboard com o usuário conectado e resumo de tutores, pets e consultas futuras.
- RF03: cadastrar, listar, pesquisar e atualizar tutores.
- RF04: cadastrar, listar e atualizar pets, sempre associados a tutor existente.
- RF05: cadastrar e listar agendamentos por data/horário, mostrando tutor e pet relacionados.
- RF06: atualizar os dados do agendamento, inclusive data, horário e status.
- RF07: persistir INSERT, SELECT e UPDATE no Supabase; apresentar mensagens de resultado.

## Requisitos não funcionais e regras
- Interface responsiva em português, com validação de campos e feedback.
- PostgreSQL/Supabase, chaves UUID, integridade referencial e RLS.
- Autenticação e senhas geridas pelo Supabase Auth; não se guarda senha em `usuarios`. Sessão da aplicação expira após oito horas.
- CPF cifrado por pgcrypto AES-256 via gatilho; chaves aleatórias independentes mantidas no Supabase Vault; HMAC SHA-256 único para impedir duplicidade. A aplicação não solicita CPF em consultas de listagem.
- Usuários autenticados têm acesso às informações da clínica; visitantes anônimos não têm acesso às tabelas.

## Funcionalidades
Login por e-mail e senha; dashboard; busca reativa de tutores; formulários de inclusão/edição; pets vinculados ao tutor; consultas ordenadas e relacionadas. Todos os formulários chamam diretamente o SDK oficial `@supabase/supabase-js`.

## Tecnologias
React 18, TypeScript, Vite, Tailwind CSS com estilos responsivos, Lucide React, Supabase JS v2, Supabase Auth, PostgreSQL, pgcrypto, Vault e Vercel.

## Modelo de dados
`usuarios` representa o perfil ligado ao `auth.users`; `tutores` armazena o CPF cifrado e seu HMAC; `pets.tutor_id` referencia `tutores.id`; `agendamentos` referencia tutor e pet e um gatilho valida que o tutor selecionado seja responsável pelo pet. Veja `der.png`.

## Segurança e dados pessoais
RLS habilitada nas quatro tabelas. Políticas liberam perfis apenas ao próprio usuário e operações da clínica somente a `authenticated`. Senhas permanecem no Auth. O CPF é cifrado no PostgreSQL, e a chave fica no Vault; o frontend recebe apenas campos selecionados, sem o CPF. Os dados iniciais são demonstrativos e não devem ser confundidos com dados reais.

## Instalação, execução e deploy
1. Execute `saep_db.sql` no SQL Editor do projeto Supabase.
2. Crie contas de equipe em Authentication → Users.
3. O pacote contém `sistema/.env.local` configurado com a URL e a chave pública fornecidas (modelo em `.env.example`). Em outro ambiente, configure essas duas variáveis localmente.
4. Na pasta `sistema`: `npm install`, `npm run dev`; para produção: `npm run build`.
5. Na Vercel, use `sistema` como diretório raiz e configure as mesmas variáveis.

## Limitações da entrega
O SQL e a aplicação são reproduzíveis, mas a execução do SQL no projeto Supabase e a publicação na Vercel exigem acesso ao painel/conta do proprietário. Não foram fornecidas credenciais administrativas; não se afirma que a configuração remota já foi aplicada. A chave `anon` não é segredo e não substitui RLS.
