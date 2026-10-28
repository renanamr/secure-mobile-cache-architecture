# Componentes (C4 – Nível 3)

Este documento detalha os componentes do **SDK Core**, seus **contratos**, o **modelo de dados** do cache e os **fluxos** de processamento. Os tipos usados são **abstratos** (`JsonValue`, `HttpHeaders`, `Integer`, `Bytes`…) para preservar a independência de linguagem; cada tecnologia faz seu próprio mapeamento.

## Sumário

- [Visão dos componentes](#visão-dos-componentes)
- [Rastreabilidade componentes × requisitos](#rastreabilidade-componentes--requisitos)
- [Detalhamento dos componentes](#detalhamento-dos-componentes)
- [Classes de dados](#classes-de-dados)
- [Modelo de dados: Cache Entry](#modelo-de-dados-cache-entry)
- [Persistência](#persistência)
- [Fluxos de processamento](#fluxos-de-processamento)
- [Implementações por plataforma](#implementações-por-plataforma)
- [Diretrizes para implementar](#diretrizes-para-implementar)

---

## Visão dos componentes

```mermaid
flowchart TB
    APP["Aplicação Mobile (Host)"]
    DEV(["Desenvolvedor Mobile"])
    API["API Backend"]
    AKS["Android Keystore"]
    IKC["iOS Keychain"]

    subgraph SDK["SDK Core"]
        F["Cache Facade"]
        RV["Root Integrity Validator"]
        O["Cache Orchestrator"]
        H["HTTP Client Module"]
        P["Cache Policy Engine"]
        S["Data Serializer and Classifier"]
        V["Integrity and Expiration Validator"]
        C["Cryptography Engine"]
        K["Key Management Module"]
        R[("Cache Repository")]
    end

    DEV -->|"configura políticas, TTL, pinning"| F
    APP -->|"requisições, credenciais, validação"| F
    F --> O
    F -->|"verifica ambiente"| RV
    F -->|"credenciais"| K
    F -->|"configurePinning"| H
    O -->|"resolve TTL e sensibilidade"| P
    O -->|"executa chamadas"| H
    O -->|"serializa e classifica"| S
    O -->|"cifra/decifra"| C
    O -->|"valida expiração e integridade"| V
    O -->|"persiste/recupera"| R
    C -->|"recupera chave"| K
    H -->|"HTTPS/TLS + Pinning"| API
    K --> AKS
    K --> IKC
```

---

## Rastreabilidade componentes × requisitos

| Componente | Responsabilidade | Requisitos atendidos |
|---|---|---|
| **Cache Facade** | Ponto único de entrada; interface pública para operações HTTP e configuração (estratégia, TTL, sensibilidade, padrão de chave) | RA-03, RA-12 |
| **HTTP Client Module** | Executar requisições; abstrair comunicação; **somente HTTPS**; *Certificate/Public Key Pinning* | RF-01, RF-03, RF-04, RNF-01, RNF-02, RA-03, RA-09, RA-11, RA-12 |
| **Cache Orchestrator** | Coordenar o fluxo; definir ordem cache/API em GET; integrar política, persistência, validação, criptografia, serialização e HTTP | RF-02, RF-09, RF-10, RF-14, RA-03, RA-06, RA-07, RA-11, RA-12 |
| **Cache Policy Engine** | Definir e resolver políticas (TTL, sensibilidade, regras de uso) por chave ou padrão de endpoint | RF-05, RF-08, RF-10, RA-05 |
| **Integrity and Expiration Validator** | Verificar expiração e integridade antes de disponibilizar a entrada | RF-06, RF-07, RF-13, RNF-06, RNF-07, RNF-11, RA-03, RA-10 |
| **Root Integrity Validator** | Detectar indícios de root (Android) ou jailbreak (iOS) | RF-15, RNF-11, RA-08 |
| **Cryptography Engine** | Cifrar/decifrar com algoritmo adequado; gerar IV/nonce apropriado a cada operação | RNF-03, RNF-04, RNF-05, RNF-06, RA-02, RA-03, RA-11, RA-12 |
| **Key Management Module** | Abstrair geração, recuperação, rotação e remoção de chaves; delegar armazenamento à plataforma | RF-11, RF-12, RNF-08, RNF-09, RNF-10, RA-03, RA-08, RA-11, RA-12 |
| **Data Serializer and Classifier** | Converter resposta HTTP para forma armazenável e associar metadados (chave, sensibilidade, temporalidade); processo inverso na leitura | RF-02, RF-05, RF-09, RNF-03, RA-03 |
| **Cache Repository** | Persistir, recuperar, remover e limpar entradas **já protegidas** | RF-02, RF-09, RF-13, RNF-03, RNF-11, RA-04, RA-11, RA-12 |

---

## Detalhamento dos componentes

### 1. Cache Facade

**Papel:** fachada pública; esconde a complexidade interna e encaminha solicitações ao Orchestrator.

```text
interface CacheFacade
  get(endpoint, queryParams, options)    : RequestResult
  post(endpoint, body, options)          : RequestResult
  put(endpoint, body, options)           : RequestResult
  patch(endpoint, body, options)         : RequestResult
  delete(endpoint, body, options)        : RequestResult
  configurePinning(pins)
  saveCredential(alias, value)
  getCredential(alias)
  deleteAllCache()
  validateAllEntries()                   : SweepReport
```

- Recebe a **estratégia de acesso**, **TTL**, **sensibilidade** e **padrão de chave** por `Options`/`CacheOptions`.
- Encaminha credenciais ao Key Management Module e *pinning* ao HTTP Client Module.

### 2. Cache Orchestrator

**Papel:** coordena obtenção, resolução, validação e persistência. Aplica cache **somente para GET**.

```text
interface CacheOrchestrator
  resolve(endpoint, queryParams, options) : RequestResult
  validateAll()                           : SweepReport
  - invalidate(endpoint)
  - getCache(endpoint, options)           : CacheResult
  - saveCache(endpoint, httpResult)
```

Lógica por estratégia:

| Estratégia | Algoritmo |
|---|---|
| `CACHE_FIRST` | `getCache` → se válido, retorna `CACHE_LOCAL`; senão rede, grava e retorna `NETWORK` |
| `NETWORK_FIRST_FALLBACK_CACHE` | Rede → sucesso: grava e retorna `NETWORK`; falha: `getCache` válido → `CACHE_FALLBACK` |
| `NETWORK_ONLY` | Rede sem consultar nem gravar cache |
| `CACHE_ONLY` | Somente `getCache`; sem entrada válida, retorna falha controlada |

Requisições de modificação (POST/PUT/PATCH/DELETE) seguem pela rede e podem disparar `invalidate(endpoint)` para evitar dados obsoletos.

### 3. HTTP Client Module

**Papel:** abstrai a comunicação; aceita **somente HTTPS** e recusa HTTP puro.

```text
interface HttpClient
  get(endpoint, queryParams, options)    : RequestResult
  post/put/patch/delete(endpoint, body, options) : RequestResult
  configurePinning(pins)
```

- *Pinning* configurável (`PinConfig`) **sem acoplar** a arquitetura a uma biblioteca de rede (RA-09).
- Implementações específicas fornecem o *pinning* (ex.: pacote `http` na PoC).

### 4. Cache Policy Engine

**Papel:** resolve políticas por chave ou padrão de endpoint.

```text
interface CachePolicyEngine
  definePolicy(keyPattern, ttl)
  resolvePolicy(endpoint)
```

Define **TTL**, **sensibilidade** e **regras de uso**. O TTL resolvido é **gravado na entrada** (`ttl_seconds`), não referenciado dinamicamente.

### 5. Data Serializer and Classifier

**Papel:** converte JSON da resposta em representação binária canônica e anexa metadados; faz o inverso na leitura.

```text
interface DataSerializerAndClassifier
  toCacheable(json)  : CacheableData
  fromCacheable(data)
```

Nunca persiste JSON em claro.

### 6. Cryptography Engine

**Papel:** cifra e decifra payloads com **AES-GCM** (mínimo AES-256 na PoC) ou equivalente.

```text
interface CryptographyEngine
  encrypt(plainText, keyRef) : EncryptedPayload
  decrypt(payload, keyRef)
  generateNonce()
```

Regras:

1. **IV/nonce aleatório e único** por operação (RNF-05).
2. Produz o **`authTag`** (RNF-06).
3. Usa **AAD** = `cache_key` + `created_at` + `ttl_seconds` (RNF-13).
4. Obtém a chave via `KeyManager` (nunca em claro no disco).
5. Algoritmo substituível por contrato (RA-02); `algorithmId` e `schema_version` permitem evolução.

### 7. Key Management Module

**Papel:** abstrai geração, recuperação, rotação e remoção de chaves; delega o armazenamento à plataforma.

```text
interface KeyManager
  generateKey(alias)
  getKey(alias)        : SecretKeyRef
  rotateKey(alias)
  deleteKey(alias)
  saveCredential(alias, value)
  getCredential(alias)
  deleteCredential(alias)

implementações: AndroidKeystoreManager, IosKeychainManager
```

O material bruto da chave **não é exposto** à camada de aplicação; trafega apenas `SecretKeyRef` (alias).

### 8. Integrity and Expiration Validator

**Papel:** valida **expiração** e **integridade** antes de entregar uma entrada.

```text
interface IntegrityAndExpirationValidator
  isExpired(entry, policy)
  isCorrupted(entry)
```

- Expiração: `created_at + ttl_seconds` comparado ao instante atual.
- Corrupção: falha na verificação do `auth_tag` (inclui metadados como AAD).
- Entradas expiradas ou corrompidas são **removidas** (RF-13).

### 9. Cache Repository

**Papel:** persistência **chave-valor** de entradas já cifradas e seus metadados; nunca grava dado em claro.

```text
interface CacheRepository
  save(key, entry)
  read(key)        : CacheEntry
  delete(key)
  deleteAll()
  clearExpired()
  readAll()        : CacheEntry[]
```

> **Observação:** na Figura 4 da dissertação, o contrato do repositório aparece rotulado como `IntegrityAndExpirationValidator` (provável erro de rotulagem). Esta documentação usa o nome `CacheRepository`, coerente com a descrição textual e com a Tabela 4.

### 10. Root Integrity Validator

**Papel:** detecta indícios de comprometimento do ambiente.

```text
interface RootIntegrityValidator
  isDeviceCompromised()

implementações: AndroidRootDetector, IosJailbreakDetector
```

A reação ao ambiente comprometido (bloquear cache, alertar, limpar dados…) é definida pela **política da biblioteca**.

---

## Classes de dados

```mermaid
classDiagram
    class Options {
        +CacheOptions cache
        +HttpHeaders headers
        +Integer sendTimeout
        +Integer receiveTimeout
    }
    class CacheOptions {
        +CacheStrategy strategy
        +Integer ttlOverride
        +String cacheKeyPattern
    }
    class CacheStrategy {
        <<enumeration>>
        CACHE_FIRST
        NETWORK_FIRST_FALLBACK_CACHE
        NETWORK_ONLY
        CACHE_ONLY
    }
    class RequestResult {
        +Integer statusCode
        +HttpHeaders headers
        +JsonValue body
        +CacheOrigin cacheOrigin
    }
    class CacheOrigin {
        <<enumeration>>
        NETWORK
        CACHE_LOCAL
        CACHE_FALLBACK
    }
    class CacheResult {
        +JsonValue json
        +CacheOrigin origin
    }
    class SweepReport {
        +Integer checked
        +Integer expiredRemoved
        +Integer corruptedRemoved
    }
    class CacheEntry {
        +String cache_key
        +Bytes cipher_text
        +Bytes encrypt_nonce
        +Bytes auth_tag
        +String key_alias
        +DateTime created_at
        +Integer ttl_seconds
        +Integer schema_version
    }
    class HttpResponse {
        +Integer statusCode
        +HttpHeaders headers
        +JsonValue body
    }
    class PinConfig {
        +String hostname
        +String[] pins
        +Boolean enforceOnSubdomains
    }
    class EncryptedPayload {
        +Bytes cipherText
        +Bytes encryptNonce
        +Bytes authTag
        +String algorithmId
    }
    class CacheableData {
        +Bytes rawBytes
        +JsonValue json
    }
    class SecretKeyRef {
        <<interface>>
        +String alias
    }

    Options --> CacheOptions
    CacheOptions --> CacheStrategy
    RequestResult --> CacheOrigin
    CacheResult --> CacheOrigin
```

| Classe | Pacote/Componente | Finalidade |
|---|---|---|
| `Options`, `CacheOptions`, `CacheStrategy`, `RequestResult` | Cache Facade | Configuração e retorno das operações |
| `CacheResult`, `CacheOrigin`, `SweepReport` | Cache Orchestrator | Resultado com origem e relatório de varredura |
| `CacheEntry` | Cache Repository | Entrada persistida |
| `HttpResponse`, `PinConfig` | HTTP Client Module | Resposta e configuração de *pinning* |
| `EncryptedPayload` | Cryptography Engine | Saída da cifragem |
| `CacheableData` | Data Serializer and Classifier | Dado serializado |
| `SecretKeyRef` | Key Management Module | Referência à chave por alias |

---

## Modelo de dados: Cache Entry

Há **uma única entidade autocontida**, sem relacionamentos nem *joins*. Em banco relacional, `cache_key` seria a chave primária.

| Campo | Natureza | Tipo | Descrição e justificativa |
|---|---|---|---|
| `cache_key` | Metadado (claro) | string | **Hash SHA-256** do endpoint normalizado + parâmetros de consulta, nunca o endpoint direto. Tamanho fixo, sem caracteres inválidos e sem expor dados sensíveis embutidos na URL (ex.: ID de usuário). |
| `cipher_text` | **Sensível (cifrado)** | bytes | Corpo da resposta; único campo com dado de negócio e, por isso, o único que exige confidencialidade. |
| `encrypt_nonce` | Metadado (claro) | bytes | Vetor de inicialização (IV, no AES-GCM). |
| `auth_tag` | Metadado (claro) | bytes | Tag de autenticação para validar integridade, gerada pela criptografia autenticada. |
| `key_alias` | Metadado (claro) | string | Alias da chave no Keystore/Keychain; o material bruto **nunca** toca esse armazenamento da entrada. |
| `created_at` | Metadado (claro) | datetime | Momento em que o cache foi gravado; usado com o TTL para validar uso. |
| `ttl_seconds` | Metadado (claro) | int | TTL vigente **no momento da escrita**; mudanças futuras de política não alteram entradas já gravadas. |
| `schema_version` | Metadado (claro) | int | Versão usada ao cifrar; evita retrabalho quando algoritmo ou formato evoluírem. |

> Os tipos são **sugestões** e podem ser adaptados à tecnologia.

### Autenticação com AAD

```mermaid
flowchart LR
    PT["Corpo da resposta<br/>+ identificação do endpoint"] --> ENC{{"AES-GCM"}}
    KEY["Chave (via key_alias)"] --> ENC
    IV["IV/nonce aleatório"] --> ENC
    AAD["AAD:<br/>cache_key + created_at + ttl_seconds"] --> ENC
    ENC --> CT["cipher_text"]
    ENC --> TAG["auth_tag"]
```

**Por quê:** se um atacante alterar `created_at` ou `ttl_seconds` para **estender a validade**, o `auth_tag` deixa de conferir e a entrada é descartada, impedindo que dados sejam alterados e persistidos indefinidamente.

---

## Persistência

O repositório é modelado como **interface chave-valor simples**.

| Opção | Aplicabilidade | Observação |
|---|---|---|
| **SQLite** | Recomendado (referência) | Nativo em Android/iOS, sem dependência externa; permite indexar `ttl_seconds`/`created_at`, tornando `clearExpired()` uma consulta indexada |
| Arquivo por chave (nome = hash) | Alternativa minimalista | Mais simples, porém limpeza de expirados exige ler metadados de cada arquivo |
| SQLCipher (ou banco cifrado em disco) | Apenas defesa em profundidade | Dispensável, pois os dados já chegam cifrados; não nativo e com menor rendimento |

SQLite é **implementação de referência, não dependência obrigatória** (RA-04).

---

## Fluxos de processamento

### Gravação de cache (GET com estratégia de rede)

```mermaid
sequenceDiagram
    autonumber
    participant App as App Host
    participant F as Cache Facade
    participant O as Cache Orchestrator
    participant P as Cache Policy Engine
    participant H as HTTP Client Module
    participant API as API Backend
    participant S as Serializer/Classifier
    participant C as Cryptography Engine
    participant K as Key Management
    participant R as Cache Repository

    App->>F: GET /recurso (estratégia de rede)
    F->>O: encaminha leitura
    O->>P: resolve TTL e sensibilidade da chave
    P-->>O: política
    O->>H: executa GET via HTTPS
    H->>API: GET https://... (TLS + Pinning)
    API-->>H: 200 + JSON
    H-->>O: resposta HTTP
    O->>S: serializa e classifica
    S-->>O: dados serializados + metadados
    O->>C: solicita cifragem do payload
    C->>K: recupera chave simétrica
    K-->>C: referência da chave
    C-->>O: payload cifrado + IV/nonce + authTag
    O->>R: persiste entrada cifrada + metadados
    R-->>O: confirma armazenamento
    O-->>F: resposta obtida da rede
    F-->>App: resposta (origem: NETWORK)
```

**Garantias:** o armazenamento local **nunca recebe conteúdo em claro** — os dados passam por classificação, proteção criptográfica e persistência.

### Leitura de cache (cache válido)

```mermaid
sequenceDiagram
    autonumber
    participant O as Cache Orchestrator
    participant R as Cache Repository
    participant V as Integrity & Expiration Validator
    participant C as Cryptography Engine
    participant K as Key Management

    O->>R: read(cache_key)
    R-->>O: CacheEntry
    O->>V: isExpired(entry, policy)
    V-->>O: não expirada
    O->>V: isCorrupted(entry)
    V-->>O: íntegra (AuthTag + AAD)
    O->>C: decrypt(payload, keyRef)
    C->>K: getKey(alias)
    K-->>C: SecretKeyRef
    C-->>O: dado em claro (memória)
    Note over O: Retorna com origem CACHE_LOCAL
```

### Ciclo de vida

```mermaid
stateDiagram-v2
    [*] --> Valido: GET com sucesso / save(cache)
    Valido --> Expirado: created_at + ttl_seconds vencido
    Valido --> Corrompido: verificarIntegridade() [auth_tag inválido]
    Expirado --> Excluido: delete(cache_key)
    Corrompido --> Excluido: delete(cache_key)
    Excluido --> [*]
```

| Estado | Condição | Ação |
|---|---|---|
| **Válido** | Dentro do TTL e `auth_tag` íntegro | Retorna o cache |
| **Expirado** | `created_at + ttl_seconds` ultrapassado | Remove (`delete(cache_key)`) |
| **Corrompido** | `auth_tag` inválido | Remove (`delete(cache_key)`) |
| **Excluído** | Entrada removida | Fim do ciclo |

> Na Figura 7 da dissertação, a condição de expiração aparece como `created_at + ttl_seconds > date_now`; semanticamente, a entrada expira quando `created_at + ttl_seconds` é **menor ou igual** ao instante atual. Esta documentação usa a formulação semântica.

### Tratamento de falhas

| Situação | Comportamento esperado |
|---|---|
| Entrada inexistente | Segue pela rede e cria nova entrada válida |
| Entrada expirada | Não é usada; é removida e atualizada conforme o fluxo |
| Entrada corrompida ou metadados adulterados | Detectada pelo `auth_tag`; conteúdo **não** é entregue; entrada removida |
| Chave indisponível | Falha controlada, sem uso indevido do conteúdo |
| Rede indisponível (`NETWORK_FIRST_FALLBACK_CACHE`) | Usa entrada **válida** como `CACHE_FALLBACK` |
| Dispositivo com root/jailbreak | Aplica o comportamento definido pela política |

---

## Implementações por plataforma

| Abstração | Android | iOS | PoC Flutter |
|---|---|---|---|
| `KeyManager` | `AndroidKeystoreManager` (Keystore, TEE/StrongBox) | `IosKeychainManager` (Keychain/Secure Enclave) | `flutter_secure_storage` |
| `RootIntegrityValidator` | `AndroidRootDetector` | `IosJailbreakDetector` | detectores por plataforma |
| `HttpClient` | Cliente HTTP com *pinning* | Cliente HTTP com *pinning* | pacote `http` |
| `CacheRepository` | SQLite | SQLite | `sqflite` |
| `CryptographyEngine` | AES-GCM | AES-GCM | AES-256-GCM (implementação direta, NIST SP 800-38D / RFC 5116) |

---

## Diretrizes para implementar

1. **Defina primeiro os contratos** (interfaces acima) e só então escolha as bibliotecas.
2. **Nunca persista dado sensível em claro**; cifre antes do `CacheRepository.save`.
3. **Gere um IV/nonce novo** a cada cifragem.
4. **Inclua `cache_key`, `created_at` e `ttl_seconds` como AAD**.
5. **Armazene apenas o `key_alias`**; o material da chave fica no Keystore/Keychain.
6. **Valide expiração e integridade antes de decifrar** e antes de entregar.
7. **Remova** entradas expiradas ou corrompidas; execute `clearExpired()` periodicamente.
8. **Aceite somente HTTPS** e permita *pinning* por configuração.
9. **Isole o código de plataforma** em adaptadores.
10. **Registre `schema_version` e `algorithmId`** para permitir evolução.
11. **Não deixe segredos *hardcoded*** nem dados sensíveis em logs/arquivos temporários (`MASVS-CODE`/`MASVS-STORAGE`).
12. **Documente cada teste** com identificador, requisito, componente, categoria MASVS, procedimento, resultado esperado/observado e evidências.

---

**Navegação:** [Visão geral](visao_geral.md) · [Contexto](contexto.md) · [Requisitos](../02-requisitos/requisitos.md)
