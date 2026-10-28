# Contexto da Arquitetura (C4 – Níveis 1 e 2)

A arquitetura é documentada com o **C4 Model**, que descreve o sistema em níveis progressivos de detalhe. Este documento cobre os dois primeiros níveis:

| Nível | Diagrama | Documento |
|---|---|---|
| 1 | Contexto | este documento |
| 2 | *Containers* | este documento |
| 3 | *Components* | [componentes.md](componentes.md) |

## Sumário

- [Diagrama de Contexto (nível 1)](#diagrama-de-contexto-nível-1)
- [Diagrama de Containers (nível 2)](#diagrama-de-containers-nível-2)
- [Fronteiras de confiança](#fronteiras-de-confiança)
- [Responsabilidades de integração](#responsabilidades-de-integração)

---

## Diagrama de Contexto (nível 1)

> **Adaptação do C4:** neste trabalho, o diagrama de contexto delimita a **biblioteca de cache seguro** como o sistema central e representa os elementos externos a ela (inclusive o app host) como sistemas externos, para facilitar a compreensão do uso da solução.

```mermaid
flowchart LR
    DEV(["👤 Desenvolvedor Mobile<br/>Integra a biblioteca em um app<br/>iOS ou Android"])

    subgraph CENTRAL[" "]
        LIB["<b>Biblioteca de Cache Seguro</b><br/>[Sistema de software]<br/>Em conformidade com o OWASP, realiza chamadas HTTP, faz cache<br/>de respostas GET e valida integridade/expiração"]
    end

    APP["Aplicação Mobile (Host)<br/>[Sistema externo]<br/>App iOS/Android que embarca a biblioteca<br/>e consome sua API pública"]
    AKS["Android Keystore<br/>[Sistema externo]<br/>Gera/armazena chaves em hardware seguro<br/>(TEE/StrongBox)"]
    IKC["iOS Keychain<br/>[Sistema externo]<br/>Credenciais e chaves, com suporte<br/>ao Secure Enclave"]
    API["API Backend<br/>[Sistema externo]<br/>Serviço REST/HTTP; fonte de verdade<br/>dos dados em JSON"]

    DEV -->|"Configura políticas de cache, TTL,<br/>sensibilidade e pinning por endpoint"| LIB
    DEV -->|"Desenvolve o app e<br/>integra com a biblioteca"| APP
    APP -->|"Invoca requisições HTTP;<br/>salva/recupera chaves e credenciais;<br/>solicita verificação de expiração<br/>e integridade"| LIB
    LIB -->|"Gera/armazena/recupera chave<br/>em hardware seguro (build Android)"| AKS
    LIB -->|"Gera/armazena/recupera chave<br/>em hardware seguro (build iOS)"| IKC
    LIB -->|"Executa requisições via HTTPS/TLS<br/>com Certificate/Public Key Pinning"| API
```

### Elementos

| Elemento | Tipo | Descrição |
|---|---|---|
| **Desenvolvedor Mobile** | Ator | Único ator. Integra a biblioteca ao app e configura políticas de cache, TTL e *pinning*. |
| **Biblioteca de Cache Seguro** | Sistema central | Implementação da arquitetura: HTTP, cache seguro, validação de integridade e expiração. |
| **Aplicação Mobile (Host)** | Sistema externo | App Android, iOS ou híbrido que usa a biblioteca como infraestrutura reutilizável. |
| **Android Keystore** | Sistema externo | Geração e armazenamento de chaves em hardware seguro (TEE/StrongBox). |
| **iOS Keychain** | Sistema externo | Credenciais e chaves, com suporte ao Secure Enclave. |
| **API Backend** | Sistema externo | Serviço REST/HTTP consumido pelo app; fonte de verdade dos dados. |

### Relacionamentos

| Origem → Destino | Descrição |
|---|---|
| Desenvolvedor → Biblioteca | Configura política de cache, TTL, sensibilidade e *pinning* por endpoint |
| Desenvolvedor → App | Desenvolve e integra a biblioteca |
| App → Biblioteca | Invoca requisições, salva/recupera chaves e credenciais, solicita verificação de expiração e integridade |
| Biblioteca → Android Keystore | Gera, armazena e recupera chave em hardware seguro (build Android) |
| Biblioteca → iOS Keychain | Gera, armazena e recupera chave em hardware seguro (build iOS) |
| Biblioteca → API Backend | Requisições via HTTPS/TLS com *Certificate/Public Key Pinning* |

### Pontos de atenção

- **Camada intermediária:** o app **não** fala diretamente com a API; a comunicação passa pela biblioteca, que decide, conforme a estratégia, entre usar entrada local ou nova requisição.
- **Ambientes seguros da plataforma:** Keystore e Keychain geram, guardam e recuperam as chaves, evitando que material sensível seja manipulado ou persistido em texto simples na área comum do app.
- **Configuração pelo desenvolvedor:** políticas, TTL e *pinning* são definidos **na integração** entre app e biblioteca.

---

## Diagrama de Containers (nível 2)

Neste nível, o foco são as **unidades executáveis/distribuíveis** e os agrupamentos de responsabilidade. Há pouca alteração em relação ao nível anterior: a biblioteca passa a ser representada pelo *container* **SDK Core**.

```mermaid
flowchart LR
    DEV(["👤 Desenvolvedor Mobile"])
    APP["Aplicação Mobile (Host)<br/>[Sistema externo]"]

    subgraph LIB["Biblioteca de Cache Seguro [Sistema de software]"]
        SDK["<b>SDK Core</b><br/>[Container: biblioteca/SDK]<br/>Artefato único distribuído e integrado ao binário<br/>da aplicação (biblioteca estática/dinâmica)"]
    end

    AKS["Android Keystore<br/>(TEE/StrongBox)"]
    IKC["iOS Keychain<br/>(Secure Enclave)"]
    API["API Backend<br/>(REST/HTTP, JSON)"]

    DEV -->|"Configura políticas, TTL,<br/>sensibilidade e pinning"| SDK
    DEV -->|"Desenvolve e integra"| APP
    APP -->|"API pública:<br/>requisições, credenciais,<br/>verificação de cache"| SDK
    SDK -->|"Chave em hardware seguro<br/>(Android)"| AKS
    SDK -->|"Chave em hardware seguro<br/>(iOS)"| IKC
    SDK -->|"HTTPS/TLS + Pinning"| API
```

### Container: SDK Core

| Atributo | Valor |
|---|---|
| **Tipo** | Biblioteca/SDK (estática ou dinâmica) |
| **Distribuição** | Embarcada no binário do app host |
| **Interface** | **API pública única** (Cache Facade) |
| **Encapsula** | Armazenamento, validação, criptografia, gestão de chaves, rede e políticas |
| **Dependências externas** | Keystore/Keychain (chaves) e API Backend (dados) |

O app host interage com o SDK Core **apenas pela API pública**, sem conhecer detalhes internos de armazenamento, validação ou criptografia. A decomposição interna está em [componentes.md](componentes.md).

---

## Fronteiras de confiança

```mermaid
flowchart LR
    subgraph NC["Zona não confiável"]
        NET["Rede / Internet"]
        DISK["Armazenamento local<br/>(arquivos/SQLite)"]
    end
    subgraph APPZ["Processo do aplicativo"]
        SDK["SDK Core<br/>(dados em claro apenas em memória)"]
    end
    subgraph HW["Zona protegida"]
        KS["Keystore / Keychain"]
    end

    SDK <-->|"HTTPS/TLS + Pinning"| NET
    SDK -->|"Somente dados cifrados + metadados autenticados"| DISK
    SDK <-->|"Referência por alias<br/>(chave nunca exposta ao disco)"| KS
```

| Fronteira | Regra |
|---|---|
| Rede ↔ SDK | Somente HTTPS; *pinning* opcional configurado pela aplicação |
| SDK ↔ Disco | Nunca persiste dado sensível em claro; metadados protegidos por AAD |
| SDK ↔ Chaves | Material bruto permanece no armazenamento seguro; só o `key_alias` é referenciado |

---

## Responsabilidades de integração

| Responsabilidade | Quem |
|---|---|
| Fornecer endpoints, TTL, sensibilidade e padrões de chave | Desenvolvedor Mobile |
| Configurar *Certificate/Public Key Pinning* | Desenvolvedor Mobile |
| Escolher a estratégia de acesso por requisição | Desenvolvedor Mobile |
| Cifrar, autenticar, validar, expirar e remover entradas | SDK Core |
| Guardar chaves e credenciais | Keystore/Keychain (via adaptadores do SDK) |
| Fornecer os dados | API Backend |

---

**Navegação:** [Visão geral](visao_geral.md) · [Componentes](componentes.md)
