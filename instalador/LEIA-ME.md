# Instalação em um cliente

Para um computador por cliente, com um só usuário do Windows abrindo o programa.

O instalador leva o Firebird 5 embutido: o próprio programa abre o banco. Não há servidor, serviço, porta nem senha de banco para configurar, e outro Firebird que o cliente já tenha não é alterado nem usado.

## Gerar o instalador

1. Instale o Inno Setup 6 no computador de desenvolvimento.
2. Baixe do site oficial o zip do Firebird 5 de 32 bits (`windows-x86.zip`) e extraia em uma pasta.
3. Execute `powershell -ExecutionPolicy Bypass -File instalador\preparar.ps1 -Firebird <pasta extraída>`.

O script compila em uma cópia, copia só o que está nas listas e para se houver outro arquivo no pacote. O instalador e a lista de arquivos com os hashes (`conteudo.txt`) ficam em `lib\instalador`.

## No computador do cliente

Tenha em mãos o certificado digital A1 da empresa (`.pfx`) e a senha dele.

1. Execute o instalador `ManifestoNFe-<versão>.exe`. O Windows pede um administrador e pode avisar que o editor é desconhecido: o instalador não tem assinatura digital.
2. Abra o programa com o usuário do Windows que vai usá-lo todos os dias. Crie a senha de entrada e confirme a criação do banco vazio.
3. Entre com a senha. Em Menu, Empresas, Nova empresa, preencha razão social, CNPJ e UF, escolha o certificado, digite a senha dele e salve.
4. Em Menu, Consulta à SEFAZ, escolha Produção, digite a senha de entrada e confirme. A partir daí, cada consulta registra a Ciência da Operação em nome da empresa, com valor fiscal.
5. Feche e abra o programa. No alto da tela deve aparecer PRODUÇÃO.
6. Em Menu, Manifestações, faça a primeira consulta e confira o resultado.
7. Combine com o cliente quem guarda a senha de entrada e como será feita a cópia de segurança.

Para atualizar, feche o programa e execute o instalador novo por cima: os dados são mantidos. Se a versão nova precisar mudar a estrutura do banco, o programa faz isso ao abrir. Antes, ele guarda uma cópia na pasta `copias`, dentro da pasta de dados, e só continua se a cópia abrir. Para voltar à versão anterior, feche o programa, instale a versão antiga e coloque essa cópia no lugar do banco. O que foi consultado depois da atualização não estará nela.

## Notas canceladas e ciência recusada

A coluna Situação mostra CANCELADA quando a SEFAZ avisa o cancelamento, e não é enviada ciência para essa nota. O aviso só é recebido em uma consulta: cancelamentos que chegaram antes da versão 1.0.0.5 não aparecem.

Sem resposta ou com o serviço parado, a ciência é tentada de novo depois de 1 hora, até a nota completar 10 dias. Fora do prazo, nota cancelada ou já manifestada não são tentadas de novo; as outras recusas param na terceira. O motivo aparece na coluna Manifestação.

## Consulta à SEFAZ

A consulta começa desligada. A tela grava só `Habilitado` e `Ambiente` no `fiscal.ini`.

Cada ambiente tem o seu banco: `database.fdb` em produção e `homologacao.fdb` nos testes, criado na primeira vez que a homologação é ligada. As empresas ativas são copiadas nessa hora; depois, cada cadastro é separado. Ao trocar de ambiente, a consulta fica bloqueada até o programa ser fechado e aberto.

## Dados

Banco, configuração, senhas, certificados, XMLs e log ficam em `C:\ProgramData\ManifestoNFe`. Atualizar ou desinstalar o programa não muda essa pasta.

Outros usuários do mesmo Windows conseguem ler essa pasta. As senhas guardadas só abrem com o usuário que as criou.

Para a cópia de segurança, feche o programa e copie a pasta inteira.

Para trocar de computador ou de usuário do Windows, feche o programa e copie `database.fdb`, `homologacao.fdb` (se existir), `firebirdconnection.ini`, `fiscal.ini` e as pastas `certificados` e `nfe`. Ao abrir, o programa pede a senha de entrada que já era usada. Depois, escolha de novo o certificado de cada empresa e digite a senha dele.

Não há como recuperar a senha de entrada esquecida pela tela.

## Banco em um servidor

Na primeira configuração, marque "Usar um servidor Firebird" e informe o servidor, o banco, o usuário e a senha. O servidor deve usar a porta 3050. O programa cria o banco se ele ficar neste computador; em outro computador, crie antes com `sql\banco-inicial.sql`.

Se houver um `firebirdconnection.ini` ao lado do executável, os dados ficam ali, como nas instalações antigas.
