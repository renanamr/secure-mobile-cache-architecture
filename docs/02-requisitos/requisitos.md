# Requisitos

Este documento reúne os requisitos que nortearam o desenvolvimento do modelo arquitetural. Eles foram extraídos de uma **revisão sistemática da literatura** (que definiu os principais problemas de seguraça), dos requisitos de segurança definidos no **OWASP (MASVS)** e via análise de outras soluções já existentes.

## Sumário

- [Organização](#organização)
- [Requisitos funcionais](#requisitos-funcionais)
- [Requisitos não funcionais (segurança)](#requisitos-não-funcionais-segurança)
- [Requisitos arquiteturais](#requisitos-arquiteturais)
- [Rastreabilidade requisitos × componentes](#rastreabilidade-requisitos--componentes)
- [Mapeamento para o OWASP MASVS](#mapeamento-para-o-owasp-masvs)

## Organização

| Grupo | Prefixo | Descrição |
|---|---|---|
| Requisitos funcionais | `RF-xx` | Funcionalidades que a **biblioteca** deve oferecer ao desenvolvedor para o ciclo de cache seguro |
| Requisitos não funcionais (segurança) | `RNF-xx` | Restrições e qualidades de **segurança** a serem atendidas |
| Requisitos arquiteturais | `RA-xx` | Estruturas e diretrizes que a **arquitetura** deve seguir |


> **Nota:** diferentemente da abordagem tradicional, os requisitos funcionais descrevem o que a **biblioteca** disponibiliza ao desenvolvedor, e não ações do usuário final.


---

## Requisitos funcionais

| ID | Nome | Descrição | Prioridade |
|---|---|---|---|
| RF-01 | Consultar dados via HTTP | Realizar requisições HTTP com o método **GET**. | Alta |
| RF-02 | Armazenar respostas de requisições GET | Permitir o armazenamento em cache dos dados obtidos por requisições GET. | Alta |
| RF-03 | Realizar chamadas HTTP de modificação de dados | Realizar requisições HTTP com os métodos **POST, PUT e PATCH**. | Média |
| RF-04 | Excluir dados via HTTP | Realizar requisições HTTP com o método **DELETE**. | Média |
| RF-05 | Classificar sensibilidade dos dados | Permitir classificar a sensibilidade dos dados para definir se exigem proteção criptográfica. | Alta |
| RF-06 | Validar integridade de cache | Verificar a integridade dos dados armazenados **antes** de disponibilizá-los para consumo. | Alta |
| RF-07 | Verificar expiração de cache | Verificar se a entrada está dentro do período de validade definido. | Alta |
| RF-08 | Definir validade de cache | Permitir ao programador definir o **TTL** das entradas. | Alta |
| RF-09 | Recuperar dados do cache | Recuperar dados armazenados a partir de uma chave ou identificador. | Alta |
| RF-10 | Definir estratégia de uso de cache | Permitir definir, no uso, se a consulta prioriza o cache ou a API. | Alta |
| RF-11 | Salvar credenciais | Permitir o armazenamento de credenciais em *secure storage*. | Média |
| RF-12 | Recuperar credenciais | Permitir a recuperação de credenciais do *secure storage*. | Média |
| RF-13 | Invalidar cache | Permitir invalidar e remover dados após o período de vigência ou após modificações não autorizadas. | Alta |
| RF-14 | Usar *fallback* para cache | Permitir usar uma entrada **válida** do cache como alternativa quando a requisição à API não puder ser concluída. | Alta |
| RF-15 | Verificar uso de root/jailbreak | Verificar se o dispositivo está em modo root (Android) ou jailbreak (iOS). | Média |


---

## Requisitos não funcionais (segurança)

| ID | Nome | Descrição | Prioridade |
|---|---|---|---|
| RNF-01 | Comunicação segura | As requisições devem usar **exclusivamente HTTPS**, evitando envio de dados por HTTP não protegido. | Obrigatória |
| RNF-02 | Certificate Pinning | Prover suporte a *Certificate Pinning* para validar o certificado apresentado pelo servidor. | Média |
| RNF-03 | Criptografia do cache | Dados classificados como sensíveis devem ser **cifrados antes de persistir** no armazenamento local. | Obrigatória |
| RNF-04 | Algoritmo criptográfico | Usar **AES-GCM** ou algoritmo de nível de segurança equivalente ou superior. | Obrigatória |
| RNF-05 | IV aleatório | Usar vetores de inicialização (IV) **gerados aleatoriamente** e apropriados ao algoritmo. | Obrigatória |
| RNF-06 | Integridade do cache | Usar **AuthTag** para verificar a integridade dos dados armazenados. | Obrigatória |
| RNF-07 | Detecção de cache corrompido | Identificar alterações não autorizadas ou corrupção das entradas por meio da validação de integridade. | Obrigatória |
| RNF-08 | Proteção de credenciais | Credenciais devem permanecer protegidas por armazenamento seguro e criptografado do sistema operacional. | Obrigatória |
| RNF-09 | Armazenamento seguro por plataforma | Android: **Android Keystore**. iOS: mecanismo equivalente baseado no **iOS Keychain**. | Obrigatória |
| RNF-10 | Proteção das chaves | Chaves criptográficas devem ser armazenadas de forma segura, reduzindo exposição ou descoberta não autorizada. | Obrigatória |
| RNF-11 | Proteção contra acesso não autorizado | Impedir que dados protegidos do cache e credenciais sejam disponibilizados sem as validações de segurança necessárias. | Alta |
| RNF-12 | Validação de segurança | Os mecanismos de proteção devem ser avaliados segundo recomendações e boas práticas do **OWASP**. | Obrigatória |
| RNF-13 | Integridade de metadados | Metadados (chave de cache, data de criação e de expiração) devem entrar como **AAD** na geração do AuthTag. | Obrigatória |

---

## Requisitos arquiteturais

| ID | Nome | Descrição | Prioridade |
|---|---|---|---|
| RA-01 | Independência tecnológica | Independente de frameworks, linguagens e tecnologias; define contratos e responsabilidades implementáveis em diferentes ambientes. | Obrigatória |
| RA-02 | Abstração criptográfica | Criptografia e descriptografia definidas por interfaces/contratos independentes do algoritmo ou biblioteca específica. | Obrigatória |
| RA-03 | Separação de responsabilidades | Separar comunicação HTTP, gerenciamento do cache, aplicação de políticas, proteção criptográfica, validação de integridade e armazenamento seguro de credenciais. | Obrigatória |
| RA-04 | Abstração do armazenamento | A persistência do cache deve ser uma abstração que permita diferentes implementações sem alterar o restante da solução. | Obrigatória |
| RA-05 | Gerenciamento de políticas | Estrutura responsável por determinar as políticas das entradas: sensibilidade, validade e regras de utilização. | Obrigatória |
| RA-06 | Orquestração das operações | Estrutura que coordena o fluxo entre HTTP, políticas, armazenamento e mecanismos de segurança. | Obrigatória |
| RA-07 | Estratégias de acesso | Permitir diferentes ordens de consulta entre cache e API, incluindo priorizar cache e priorizar API com cache como *fallback*. | Alta |
| RA-08 | Adaptação por plataforma | Mecanismos dependentes de plataforma (Keystore/Keychain) implementados por **adaptadores**, sem alterar contratos das demais camadas. | Obrigatória |
| RA-09 | Suporte a Certificate Pinning | A abstração HTTP deve permitir que implementações forneçam *pinning* sem acoplar a arquitetura a uma biblioteca de rede. | Alta |
| RA-10 | Gerenciamento de integridade | Estrutura responsável por gerar e validar os códigos de autenticação das entradas. | Obrigatória |
| RA-11 | Extensibilidade | Permitir substituir ou estender armazenamento, comunicação, criptografia, credenciais e políticas sem grandes alterações. | Alta |
| RA-12 | Baixo acoplamento | Componentes dependem de abstrações e contratos bem definidos, reduzindo dependências diretas entre implementações. | Alta |
| RA-13 | Implementação de referência | Possibilitar uma instância de referência em **Flutter** para demonstrar e avaliar os contratos definidos. | Média |

---

## Rastreabilidade requisitos × componentes

Resumo de qual componente atende a quais requisitos (detalhes em [componentes.md](../03-arquitetura/componentes.md)).

| Componente | Requisitos atendidos |
|---|---|
| Cache Facade | RA-03, RA-12 |
| HTTP Client Module | RF-01, RF-03, RF-04, RNF-01, RNF-02, RA-03, RA-09, RA-11, RA-12 |
| Cache Orchestrator | RF-02, RF-09, RF-10, RF-14, RA-03, RA-06, RA-07, RA-11, RA-12 |
| Cache Policy Engine | RF-05, RF-08, RF-10, RA-05 |
| Integrity and Expiration Validator | RF-06, RF-07, RF-13, RNF-06, RNF-07, RNF-11, RA-03, RA-10 |
| Root Integrity Validator | RF-15, RNF-11, RA-08 |
| Cryptography Engine | RNF-03, RNF-04, RNF-05, RNF-06, RA-02, RA-03, RA-11, RA-12 |
| Key Management Module | RF-11, RF-12, RNF-08, RNF-09, RNF-10, RA-03, RA-08, RA-11, RA-12 |
| Data Serializer and Classifier | RF-02, RF-05, RF-09, RNF-03, RA-03 |
| Cache Repository | RF-02, RF-09, RF-13, RNF-03, RNF-11, RA-04, RA-11, RA-12 |

---

## Mapeamento para o OWASP MASVS

| Função | Componente | Categoria MASVS |
|---|---|---|
| Fluxo de requisição HTTP | HTTP Client Module | `MASVS-NETWORK` |
| Armazenamento local do cache | Cache Repository | `MASVS-STORAGE` |
| Criptografia dos dados | Cryptography Engine / Key Management Module | `MASVS-CRYPTO` |
| Validação de integridade | Integrity and Expiration Validator / Cache Repository | `MASVS-RESILIENCE` / `MASVS-STORAGE` |
| Metadados e estado do cache | Cache Repository | `MASVS-STORAGE` / `MASVS-CRYPTO` |
| Detecção de root e jailbreak | Root Integrity Validator | `MASVS-RESILIENCE` |
| Tratamento de falhas e exclusão | Integrity and Expiration Validator / Cache Repository | `MASVS-STORAGE` / `MASVS-CODE` |

> `MASVS-CODE` também se aplica a **toda a implementação** (ex.: ausência de credenciais *hardcoded*).
