# Cadastro de empresas

## Preparar o banco

O programa faz uma cópia e atualiza a estrutura do banco sozinho, na primeira vez
que abrir cada um (produção e homologação). Com um servidor Firebird, a cópia é
feita pelo próprio servidor, ao lado do banco. Se ela falhar, nada é mudado: copie
o banco, com o programa fechado, e execute nele `sql\update-database.sql`.

O script acrescenta o que faltar: UF e situação de cada empresa, um índice que
impede CNPJ repetido, o XML original, os cancelamentos e as tentativas de
ciência. Ele também troca os nomes das colunas `CIENCIA_*` para
`ACKNOWLEDGMENT_*`, com os valores. Não apaga notas e pode ser executado de novo.

## De onde sai o certificado

1. **Certificado da empresa**, escolhido na tela Empresas:
   `certificates\<CNPJ>.pfx` e a senha protegida em `pfx-<CNPJ>.dpapi`.
2. **Configuração antiga**, só para a empresa 1 e só enquanto ela não tiver um
   certificado próprio: `PfxFile` do `fiscal.ini` (ou `certificado.pfx`,
   se estiver vazio) e a senha em `pfx-production.dpapi`.

Os nomes usam o CNPJ, e não o número da empresa, porque a empresa 1 de um banco
pode não ser a empresa 1 do outro. Se faltar só o arquivo ou só a senha, a
consulta é bloqueada em vez de recorrer à configuração antiga.

A senha é protegida pelo Windows neste computador, e todos os usuários dele
podem usá-la. Em outro computador, escolha o certificado de novo.

Antes de cada consulta, o programa confere senha, chave privada, validade e a
raiz do CNPJ (8 primeiros caracteres). Se algo não bater, nada é enviado.

## De onde sai a UF

Vale a UF da empresa. Se estiver vazia, vale a do `fiscal.ini` e, na falta
dela, SP. O ambiente e o tempo limite continuam vindo só do `fiscal.ini`.
