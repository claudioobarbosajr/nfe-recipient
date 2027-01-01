# NFeRecipient

Programa para Windows que consulta na SEFAZ as notas fiscais eletrônicas (NF-e) emitidas contra o CNPJ da empresa, registra a Ciência da Operação e guarda os XMLs. Na tela, ele se chama **Manifesto NFe**.

Feito em Lazarus/Free Pascal, com os componentes do [Projeto ACBr](https://projetoacbr.com.br) e banco Firebird.

## O que ele faz

- Consulta as notas de várias empresas, cada uma com o seu certificado digital A1.
- Registra a Ciência da Operação e mostra o motivo quando a SEFAZ recusa.
- Guarda o XML original e avisa quando uma nota foi cancelada.
- Separa produção e homologação, cada uma com o seu banco.
- Protege as senhas com o recurso do próprio Windows, para uso só naquele computador.

> **Atenção:** com a consulta ligada em Produção, cada consulta registra a Ciência da Operação em nome da empresa, com valor fiscal. A consulta começa desligada. Use primeiro a homologação.

## Compilar

Você precisa de:

- Lazarus com o Free Pascal 3.2.2, para Windows de 32 bits
- Pacote `ACBr_NFe`, do ACBr

Abra `src/nferecipient.lpi` no Lazarus e compile. O executável sai em `bin`. Pela linha de comando, execute dentro da pasta `src`:

```
lazbuild --build-all nferecipient.lpi
```

## Documentação

- [Instalação e uso](installer/README.md)
- [Cadastro de empresas](docs/enterprise-registration.md)

## Testes

- `tests/manifesttests.lpr`: regras do programa, sem banco e sem rede.
- `tests/simulation.ps1`: consulta completa com uma SEFAZ simulada, com empresas e certificados fictícios. Precisa do Firebird.

## Licença

Copyright 2026 Cláudio Osmar Barbosa Junior.

O código deste projeto usa a [licença Apache 2.0](LICENSE). Ele é fornecido como está, sem garantia. Confira com o seu contador antes de usá-lo em produção.

As bibliotecas em `bin` (cliente do Firebird, OpenSSL, libxml2, libxslt e libiconv) e os esquemas XML da NF-e pertencem aos seus autores e seguem as licenças deles.
