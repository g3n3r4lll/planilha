# Modelize Studio v2.1.1

Branch de código do Modelize Studio v2.1.1.

O pacote completo da aplicação está versionado em `Modelize-Studio-v2.1.1.zip`. O `postinstall` descompacta automaticamente o código-fonte necessário (`app`, `lib`, `scripts` e configuração Next/TypeScript) antes do build.

## Vercel

- Framework: Next.js
- Build command: `npm run build`
- Environment variable obrigatória: `GEMINI_API_KEY`

Esta versão inclui a calibração de QC comercialmente utilizável, retries automáticos de até 6 tentativas por imagem, Master + 4 poses + Macro, Hard Locks e instrução manual.
