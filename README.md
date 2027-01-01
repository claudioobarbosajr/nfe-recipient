# NFeRecipient

Programa para Windows que consulta na SEFAZ as notas fiscais eletrônicas (NF-e) emitidas contra o CNPJ da empresa, registra a Ciência da Operação e guarda os XMLs. Na tela, ele se chama **Manifesto NFe**.

Feito em Lazarus/Free Pascal, com os componentes do [Projeto ACBr](https://projetoacbr.com.br) e banco Firebird.

## O que ele faz

- Consulta as notas de várias empresas, cada uma com o seu certificado digital A1.
- Registra a Ciência da Operação e mostra o motivo quando a SEFAZ recusa.
- Guarda o XML original e avisa quando uma nota foi cancelada.
- Separa produção e homologação, cada uma com o seu banco.
- Protege as senhas com o recurso do próprio Windows, para uso só naquele computador.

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
- [Documentação do projeto](docs/project-documentation.md)

## Testes

- `tests/manifesttests.lpr`: regras do programa, sem banco e sem rede.
- `tests/simulation.ps1`: consulta completa com uma SEFAZ simulada, com empresas e certificados fictícios. Precisa do Firebird.

## Licença

NFeRecipient  
Copyright 2026 Cláudio Osmar Barbosa Junior  
Licenciado sob a Apache License, versão 2.0. Este é um resumo em português; o [texto oficial](https://github.com/claudioobarbosajr/nfe-recipient/blob/main/LICENSE) está em inglês.

### O que ela permite

- Usar de graça, inclusive em empresas.
- Copiar, modificar e distribuir, até em produtos pagos.
- Usar as patentes de quem contribuiu com o código, se houver. Quem processar alguém por patente por causa do programa perde esse direito.

### O que ela exige de quem distribui

- Entregar junto uma cópia da licença.
- Manter os avisos de autoria.
- Indicar os arquivos que modificou.

### O que ela não dá

- Direito de usar o nome ou a marca do autor, além de citar a origem.

### Garantia e responsabilidade

- O programa é fornecido como está, sem garantia de nenhum tipo.
- Quem usa decide se ele serve para o seu caso e assume os riscos.
- O autor não responde por danos causados pelo uso, salvo quando a lei exigir.

As bibliotecas de terceiros seguem as licenças delas.

As bibliotecas em `bin` (cliente do Firebird, OpenSSL, libxml2, libxslt e libiconv) e os esquemas XML da NF-e pertencem aos seus autores e seguem as licenças deles.
