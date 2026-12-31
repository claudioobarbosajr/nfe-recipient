# Cadastro de empresas

## Preparar o banco

Com um servidor Firebird, o programa não altera a estrutura do banco. Antes de
usar esta versão, execute `sql\atualizar-banco.sql` nos dois bancos (produção e
homologação), com o programa fechado e depois de copiar os arquivos `.fdb`. Sem
isso, o programa avisa e não abre.

Com o Firebird embutido, o programa faz a cópia e a atualização sozinho, na
primeira vez que abrir cada banco.

O script acrescenta o que faltar: UF e situação de cada empresa, um índice que
impede CNPJ repetido, o XML original, os cancelamentos e as tentativas de
ciência. Ele não apaga nem altera notas, e pode ser executado de novo.

## De onde sai o certificado

1. **Certificado da empresa**, escolhido na tela Empresas:
   `certificados\<CNPJ>.pfx` e a senha protegida em `pfx-<CNPJ>.dpapi`.
2. **Configuração antiga**, só para a empresa 1 e só enquanto ela não tiver um
   certificado próprio: `ArquivoPFX` do `fiscal.ini` (ou `certificado.pfx`,
   se estiver vazio) e a senha em `pfx-producao.dpapi`.

Os nomes usam o CNPJ, e não o número da empresa, porque a empresa 1 de um banco
pode não ser a empresa 1 do outro. Se faltar só o arquivo ou só a senha, a
consulta é bloqueada em vez de recorrer à configuração antiga.

A senha é protegida pelo Windows para o usuário que a digitou, neste
computador. Em outro computador ou usuário, escolha o certificado de novo.

Antes de cada consulta, o programa confere senha, chave privada, validade e a
raiz do CNPJ (8 primeiros caracteres). Se algo não bater, nada é enviado.

## De onde sai a UF

Vale a UF da empresa. Se estiver vazia, vale a do `fiscal.ini` e, na falta
dela, SP. O ambiente e o tempo limite continuam vindo só do `fiscal.ini`.
