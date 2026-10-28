# Visão Geral da Arquitetura

## Sumário

- [Resumo](#resumo)
- [Princípios arquiteturais](#princípios-arquiteturais)
- [Estilo e estrutura](#estilo-e-estrutura)
- [Estratégias de acesso](#estratégias-de-acesso)
- [Fluxos principais](#fluxos-principais)
- [Modelo de segurança](#modelo-de-segurança)
- [Decisões arquiteturais](#decisões-arquiteturais)
- [Prova de conceito (Flutter)](#prova-de-conceito-flutter)
- [Estratégia de validação](#estratégia-de-validação)
- [Navegação](#navegação)

## Resumo

A arquitetura define uma **biblioteca (SDK Core)** embarcada no app móvel que atua como **camada intermediária** entre o app e as APIs. Ela decide, conforme a estratégia configurada, se a resposta vem do cache local ou da rede, e garante que tudo o que é persistido está **cifrado, autenticado e com prazo de validade**.

Diferencial: a solução **não se limita a proteger o dado em repouso**; ela também cobre o **fluxo de comunicação** (HTTPS e *pinning*) e concilia segurança com os ganhos de desempenho do cache.

## Princípios arquiteturais

| Princípio | Descrição | Requisitos |
|---|---|---|
| **Independência de tecnologia** | Contratos e responsabilidades sem dependência de framework, linguagem ou biblioteca | RA-01 |
| **Modularidade e separação de responsabilidades** | Cada componente com um papel único | RA-03 |
| **Programar para abstrações** | Dependência de contratos, não de implementações | RA-02, RA-04, RA-12 |
| **Segurança por padrão** | Dados sensíveis nunca tocam o disco em claro; HTTPS obrigatório | RNF-01, RNF-03 |
| **Integridade verificável** | `AuthTag` com metadados como AAD | RNF-06, RNF-13 |
| **Adaptação por plataforma** | Particularidades de Android/iOS isoladas em adaptadores | RA-08 |
| **Extensibilidade** | Substituir módulos sem afetar o contrato público | RA-11 |
| **Rastreabilidade com o OWASP** | Cada componente mapeado a categorias MASVS | RNF-12 |

## Estilo e estrutura

Arquitetura **modular em camadas lógicas**, com **Façade** como ponto de entrada e **Orchestrator** como coordenador (padrão *Strategy* para estratégias de acesso).

```mermaid
flowchart TB
    subgraph APP[Aplicação Host]
        UI[Código do app]
    end

    subgraph SDK[SDK Core]
        direction TB
        F[Cache Facade<br/><i>Interface pública</i>]
        O[Cache Orchestrator<br/><i>Coordenação do fluxo</i>]

        subgraph POLIT[Políticas e dados]
            P[Cache Policy Engine]
            S[Data Serializer and Classifier]
        end

        subgraph SEG[Segurança]
            C[Cryptography Engine]
            K[Key Management Module]
            V[Integrity and Expiration Validator]
            R[Root Integrity Validator]
        end

        subgraph INFRA[Infraestrutura]
            H[HTTP Client Module]
            D[(Cache Repository)]
        end

        F --> O
        O --> P
        O --> S
        O --> C
        O --> V
        O --> H
        O --> D
        C --> K
        F --> R
    end

    UI --> F
    K --> KS[Android Keystore / iOS Keychain]
    H --> API[API Backend]
```

### Papel de cada grupo

| Grupo | Componentes | Responsabilidade |
|---|---|---|
| Entrada e coordenação | Cache Facade, Cache Orchestrator | API pública e orquestração do fluxo |
| Políticas e dados | Cache Policy Engine, Data Serializer and Classifier | TTL, sensibilidade, serialização e metadados |
| Segurança | Cryptography Engine, Key Management Module, Integrity and Expiration Validator, Root Integrity Validator | Cifragem, chaves, integridade, expiração e ambiente |
| Infraestrutura | HTTP Client Module, Cache Repository | Rede (HTTPS/*pinning*) e persistência |

Detalhes em [componentes.md](componentes.md).

## Estratégias de acesso

Configuradas por requisição via `CacheOptions.strategy` (RF-10, RA-07):

| Estratégia | Comportamento | Uso típico |
|---|---|---|
| `CACHE_FIRST` | Usa cache válido; só vai à rede se não houver | Dados estáveis, economia de requisições |
| `NETWORK_FIRST_FALLBACK_CACHE` | Tenta a rede; se falhar, usa cache válido | Dados que precisam ser atuais, com tolerância offline |
| `NETWORK_ONLY` | Ignora cache | Dados críticos ou muito voláteis |
| `CACHE_ONLY` | Somente cache | Modo offline |

A origem do resultado é informada ao app por `CacheOrigin`: `NETWORK`, `CACHE_LOCAL` ou `CACHE_FALLBACK`.

## Fluxos principais

### Gravação (GET com sucesso)

```mermaid
sequenceDiagram
    autonumber
    participant App as App Host
    participant F as Cache Facade
    participant O as Cache Orchestrator
    participant P as Cache Policy Engine
    participant H as HTTP Client Module
    participant S as Serializer/Classifier
    participant C as Cryptography Engine
    participant K as Key Management
    participant R as Cache Repository

    App->>F: get(endpoint, params, options)
    F->>O: resolve(...)
    O->>P: resolvePolicy(endpoint)
    P-->>O: TTL + sensibilidade
    O->>H: get(...) via HTTPS (+ pinning)
    H-->>O: resposta HTTP
    O->>S: toCacheable(json)
    S-->>O: dados + metadados
    O->>C: encrypt(payload, keyRef)
    C->>K: getKey(alias)
    K-->>C: SecretKeyRef
    C-->>O: EncryptedPayload (cipher, nonce, authTag)
    O->>R: save(key, entry)
    R-->>O: confirmação
    O-->>F: resultado (origem: NETWORK)
    F-->>App: RequestResult
```

### Leitura com cache válido

1. O Orchestrator consulta a política e busca a entrada no repositório.
2. O **Integrity and Expiration Validator** verifica **expiração** e **integridade** (`AuthTag` + AAD).
3. Se válida, o Cryptography Engine decifra e o resultado retorna com origem `CACHE_LOCAL`.
4. Se **expirada** ou **corrompida**, a entrada é **removida** e o fluxo segue conforme a estratégia (rede ou *fallback*).

### Ciclo de vida da entrada

```mermaid
stateDiagram-v2
    [*] --> Valido: GET com sucesso / save(cache)
    Valido --> Expirado: created_at + ttl_seconds vencido
    Valido --> Corrompido: AuthTag inválido
    Expirado --> Excluido: delete(cache_key)
    Corrompido --> Excluido: delete(cache_key)
    Excluido --> [*]
```

## Modelo de segurança

| Ameaça | Mitigação | Requisitos |
|---|---|---|
| Leitura de dados no disco | Cifragem AES-GCM antes de persistir | RNF-03, RNF-04 |
| Reuso de IV | IV/nonce aleatório por operação | RNF-05 |
| Adulteração do cache (*poisoning*) | `AuthTag` + detecção de corrupção | RNF-06, RNF-07 |
| Extensão indevida da validade | `ttl_seconds`, `created_at` e `cache_key` como **AAD** | RNF-13 |
| Exposição de chaves | Chaves no Keystore/Keychain; só o `key_alias` é persistido | RNF-09, RNF-10 |
| Vazamento de dados via URL | `cache_key` é **hash SHA-256** do endpoint normalizado | modelo de dados |
| Interceptação de tráfego | HTTPS obrigatório + *Certificate/Public Key Pinning* | RNF-01, RNF-02 |
| Dispositivo comprometido | Detecção de root/jailbreak e política associada | RF-15 |
| Uso de cache expirado | Verificação de TTL antes de entregar | RF-07 |

**Fronteira de confiança:** apenas o **corpo da resposta** (e a identificação do endpoint) é cifrado; os metadados ficam em claro, porém **autenticados** pelo `AuthTag`.

## Decisões arquiteturais

| # | Decisão | Justificativa |
|---|---|---|
| D1 | Arquitetura como artefato principal; biblioteca Flutter como PoC | Evita obsolescência por troca de framework |
| D2 | Persistência como interface **chave-valor** simples | Domínio sem relacionamentos nem *joins* |
| D3 | **SQLite** como implementação de referência (não obrigatória) | Nativo em Android/iOS; permite índice em `ttl_seconds`/`created_at` e limpeza eficiente |
| D4 | Arquivo por chave como alternativa minimalista | Mais simples, porém a limpeza exige ler metadados de cada arquivo |
| D5 | SQLCipher apenas como defesa em profundidade | Dados já chegam cifrados ao repositório; menor rendimento e implementação não nativa |
| D6 | `cache_key` = hash SHA-256 | Tamanho fixo, sem caracteres inválidos e sem expor dados na URL |
| D7 | TTL gravado na entrada (`ttl_seconds`) | Mudança futura de política não altera entradas antigas |
| D8 | `schema_version` na entrada | Permite evoluir algoritmo ou formato sem retrabalho |
| D9 | Chaves nunca persistidas em claro | `key_alias` referencia a chave no armazenamento seguro da plataforma |
| D10 | Tipos de dados abstratos (`JsonValue`, `HttpHeaders`, `Integer`) | Preserva independência de linguagem |


## Estratégia de validação

1. **Mapear** componentes aos controles do **MASVS**.
2. **Definir e executar** testes baseados no **MASTG** (análise estática, dinâmica e manipulação controlada dos dados).
3. **Analisar evidências** (tráfego, arquivos persistidos, logs, testes automatizados), com apoio do **MobSF**.

Cenários mínimos de ciclo de vida: cache inexistente, válido, expirado, corrompido, metadados inválidos, falha na recuperação e exclusão. Em uso real, medem-se **tempo de resposta**, **quantidade de requisições**, consumo de rede/energia e experiência percebida.

## Navegação

- Anterior: [Requisitos](../02-requisitos/requisitos.md)
- Próximo: [Contexto (C4 – níveis 1 e 2)](contexto.md)
- Detalhamento: [Componentes (C4 – nível 3)](componentes.md)
