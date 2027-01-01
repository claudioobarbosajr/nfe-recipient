# Documentação do projeto

O NFeRecipient é um programa para Windows que busca na SEFAZ as notas fiscais eletrônicas (NF-e) emitidas contra o CNPJ da empresa, registra a Ciência da Operação e guarda os XMLs. Na tela, ele se chama **Manifesto NFe**.

Este documento descreve a versão 1.0.0.7.

1. [Visão geral](#1-visão-geral)
2. [Requisitos](#2-requisitos)
3. [Escolhas de tecnologia](#3-escolhas-de-tecnologia)
4. [Arquitetura](#4-arquitetura)
5. [Modelo de dados](#5-modelo-de-dados)
6. [Fluxo da consulta](#6-fluxo-da-consulta)
7. [Segurança, implantação e testes](#7-segurança-implantação-e-testes)
8. [Próximos passos](#8-próximos-passos)

## 1. Visão geral

O programa foi criado a partir de uma necessidade real dos clientes. O projeto começou em maio de 2026 e é de autoria de Cláudio O. Barbosa Jr.

O código é aberto, com a [licença Apache 2.0](../LICENSE).

## 2. Requisitos

### Requisitos funcionais

| Código | O programa deve | Onde está |
| --- | --- | --- |
| RF01 | Pedir uma senha de entrada e permitir trocá-la | `ulogincontroller`, `upasswordcontroller` |
| RF02 | Cadastrar, editar, ativar e desativar empresas | `uenterprisecontroller`, `uenterpriseeditcontroller` |
| RF03 | Guardar um certificado digital A1 para cada empresa | `ucertificateservice` |
| RF04 | Buscar na SEFAZ as NF-e emitidas contra o CNPJ da empresa | `unfemanifestservice` |
| RF05 | Registrar a Ciência da Operação das notas pendentes | `unfemanifestservice` |
| RF06 | Mostrar o motivo quando a ciência é recusada ou não é enviada | `unfemanifestutil` |
| RF07 | Destacar as notas canceladas e não enviar ciência para elas | `unfemanifestutil` |
| RF08 | Listar as notas da empresa escolhida e salvar o XML completo | `umaincontroller` |
| RF09 | Ligar, desligar e trocar o ambiente da consulta: homologação ou produção | `uquerymodecontroller` |
| RF10 | Criar o banco na primeira execução e atualizar sua estrutura | `usetupservice` |
| RF11 | Converter os dados, a configuração e as senhas das versões anteriores | `udataupgradeservice` |

### Requisitos não funcionais

| Código | Tema | Como é atendido |
| --- | --- | --- |
| RNF01 | Segurança | Senhas guardadas com a proteção do Windows (DPAPI), para uso só naquele computador; no banco fica só o hash da senha de entrada |
| RNF02 | Prevenção de erro | A consulta começa desligada; para ligar em produção, o programa pede a senha e uma confirmação |
| RNF03 | Integridade | Notas e posição da consulta são gravadas na mesma transação |
| RNF04 | Fidelidade | O XML é guardado com os bytes recebidos, para não invalidar a assinatura |
| RNF05 | Uso do serviço | Quando não há mais documentos, a próxima consulta espera uma hora; se a SEFAZ limita o uso ou para, os envios são interrompidos |
| RNF06 | Separação | Homologação e produção usam bancos diferentes |
| RNF07 | Implantação | Funciona em Windows 10 ou mais novo, sem servidor de banco para instalar |
| RNF08 | Manutenção | Regras separadas das telas e do banco, com testes automáticos |

## 3. Escolhas de tecnologia

O programa usa Object Pascal, com Lazarus e Free Pascal 3.2.2, e banco de dados Firebird.

### Lazarus

- **Gratuito:** o ambiente reúne editor, compilador e desenho de telas.
- **Integração fiscal pronta:** funciona com o [Projeto ACBr](https://projetoacbr.com.br), que já traz a comunicação com a SEFAZ, a assinatura e os esquemas da NF-e.
- **Aplicativo nativo:** o código é compilado em um executável de 32 bits para Windows.

### Firebird

- **Dentro do programa:** o Firebird 5 é embutido, sem servidor para instalar. O mesmo código também acessa um servidor.
- **Transações:** as notas e a posição da consulta são confirmadas juntas ou desfeitas juntas.
- **Um arquivo por banco:** a cópia de segurança é feita com o programa fechado, copiando a pasta de dados.

O acesso ao banco usa os componentes SQLDB, que acompanham o Free Pascal.

## 4. Arquitetura

O código segue o modelo MVC (Model, View, Controller), com camadas próprias para regras, serviços e acesso ao banco.

```mermaid
flowchart LR
  V["View<br/>src/views"] <--> C["Controller<br/>src/controllers"]
  C --> S["Services e regras<br/>src/services e src/utils"]
  C --> R["Repositories<br/>src/repositorys"]
  S --> R
  S --> Z["SEFAZ<br/>pelo ACBrNFe"]
  R --> M["Model<br/>src/models"]
  R --> F["Firebird<br/>um banco por ambiente"]
```

| Camada | Responsabilidade | Exemplo |
| --- | --- | --- |
| Model | Representar os dados, sem conhecer tela nem banco | `TNFeManifestModel` |
| View | Mostrar a tela e repassar os cliques | `TMainView` |
| Controller | Receber os eventos e decidir o que chamar | `TMainController` |
| Services | Executar a consulta, a configuração do banco e a conferência dos certificados | `TNFeManifestService` |
| Regras | Decidir sem acessar tela, banco nem rede | `TNFeManifestUtil` |
| Repositories | Ler e gravar os modelos no banco | `TNFeManifestRepository` |

### Decisões que aparecem no código

- **Eventos ligados pelo controlador.** A tela expõe seus eventos, e o controlador se conecta a eles ao ser criado.
- **Interfaces entre as camadas.** Repositórios, conexão e registro de erros são usados por interfaces, como `IRepositoryProvider`.
- **SQL gerado pelos modelos.** Os comandos comuns de leitura e gravação são montados a partir das propriedades publicadas de cada modelo.
- **SEFAZ substituível nos testes.** O serviço permite trocar o componente que fala com a SEFAZ por uma simulação.

## 5. Modelo de dados

O banco tem cinco tabelas. Uma empresa pode ter muitas notas, e cada nota pertence a uma só empresa.

| Tabela | O que guarda | Chave e vínculo |
| --- | --- | --- |
| `ENTERPRISE` | Razão social, CNPJ, UF, situação e posição da última consulta | `ID`; CNPJ sem repetição |
| `NFE_MANIFEST` | Chave de acesso, emissor, data, valor, XML, ciência e cancelamento | `ID`; `ID_ENTERPRISE` aponta para a empresa |
| `NFE_CANCELLATION` | Cancelamentos avisados pela SEFAZ, mesmo sem a nota no banco | Empresa e chave de acesso |
| `ACCESS_KEY` | Hash da senha de entrada | Um registro |
| `SCHEMA_VERSION` | Versão da estrutura do banco, hoje a 4 | Número da versão |

A posição da consulta é o NSU (Número Sequencial Único), que a SEFAZ atribui a cada documento. O programa guarda o último recebido e o maior disponível para saber de onde continuar.

A estrutura completa está em [initial-database.sql](../sql/initial-database.sql).

## 6. Fluxo da consulta

A consulta começa quando a pessoa clica em Menu, Manifestações. Se o ambiente, a empresa ou o certificado tiver problema, nada é enviado.

1. **Conferir o ambiente.** Se a consulta estiver desligada, ou se o ambiente mudou com o programa aberto, nada é enviado.
2. **Conferir a empresa e o certificado.** O programa verifica a situação da empresa, a senha, a chave privada, a validade e a raiz do CNPJ do certificado.
3. **Pedir os documentos.** A consulta parte do último NSU gravado. Se já não havia documentos, ela só é refeita depois de uma hora.
4. **Gravar em uma transação.** O registro da empresa é bloqueado, para outra consulta não mudar o NSU ao mesmo tempo. Notas, cancelamentos e novo NSU entram juntos. Se houver erro, o NSU não avança.
5. **Enviar a Ciência da Operação.** Ela vai só para notas sem XML completo, sem cancelamento e sem ciência registrada ou recusada em definitivo. Se a SEFAZ limita o uso, está parada ou não responde, os envios seguintes ficam para depois.
6. **Mostrar o resultado.** A tela informa notas novas, ciências registradas, falhas e recusas.

O XML completo chega em uma consulta posterior à ciência. Até lá, a lista mostra o resumo da nota.

### Quando a ciência não é aceita

| Situação | O que o programa faz |
| --- | --- |
| Sem resposta ou serviço parado | Pode tentar de novo depois de uma hora, até a nota completar 10 dias |
| Fora do prazo, nota cancelada ou já manifestada | Não tenta de novo |
| Outra recusa | Para na terceira |

## 7. Segurança, implantação e testes

### Segurança

- As senhas de entrada, do banco e dos certificados são guardadas com a proteção do Windows (DPAPI) e só abrem naquele computador.
- O banco guarda a senha de entrada como hash PBKDF2 com SHA-256, 200 mil repetições e um valor aleatório.
- O certificado precisa ter a mesma raiz de CNPJ da empresa. Se não tiver, nada é enviado.

### Implantação

O instalador leva o Firebird 5 embutido e não altera outro Firebird que já exista no computador.

1. Execute o instalador e abra o programa.
2. Crie a senha de entrada e confirme a criação do banco.
3. Cadastre a empresa e escolha o certificado A1.
4. Ligue a consulta.

Os dados ficam em `C:\ProgramData\NFeRecipient` e são mantidos nas atualizações e na desinstalação. Quando a estrutura do banco muda, o programa guarda uma cópia, atualiza e compara as quantidades de empresas e notas de antes e depois.

O passo a passo completo está em [Instalação e uso](../installer/README.md). O cadastro está em [Cadastro de empresas](enterprise-registration.md).

### Testes

| Conjunto | Testes | O que confere |
| --- | --- | --- |
| Regras | 103 | Consulta, ambiente, empresas, configuração e conversão de dados, sem banco nem rede |
| Simulação | 61 | Consulta completa e conversão de bancos anteriores, com Firebird 5, uma SEFAZ simulada, empresas e certificados fictícios |

## 8. Próximos passos

- Enviar também a Confirmação da Operação, o Desconhecimento da Operação e a Operação não Realizada.
- Assinar digitalmente o instalador.
