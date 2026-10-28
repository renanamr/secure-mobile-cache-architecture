# Glossário

Termos, siglas e conceitos usados na documentação da arquitetura. Ordem alfabética.

## A

| Termo | Definição |
|---|---|
| **AAD** (*Additional Authenticated Data*) | Dados adicionais que **não são cifrados**, mas são **autenticados** junto ao texto cifrado. Na arquitetura, `cache_key`, `created_at` e `ttl_seconds` entram como AAD para que qualquer alteração invalide o `auth_tag`. |
| **AEAD** (*Authenticated Encryption with Associated Data*) | Modelo de criptografia que garante **confidencialidade e integridade** simultaneamente (RFC 5116). |
| **AES-GCM** | Algoritmo AES no modo *Galois/Counter Mode*, um esquema AEAD (NIST SP 800-38D). Algoritmo de referência da arquitetura (AES-256-GCM na PoC). |
| **Agnóstico a tecnologia** | Característica de uma solução cujos princípios e contratos não dependem de linguagem, framework ou biblioteca específicos. |
| **Alias (de chave)** | Identificador que referencia uma chave guardada no Keystore/Keychain, sem expor o material bruto (`key_alias`). |
| **Android Keystore** | Provedor nativo do Android para geração e armazenamento de chaves criptográficas, inclusive em hardware seguro (TEE/StrongBox). |
| **API Backend** | Serviço REST/HTTP consumido pelo app; fonte de verdade dos dados. |
| **Adaptador** | Implementação concreta de uma abstração (ex.: `AndroidKeystoreManager` para `KeyManager`). |
| **AuthTag** (*Authentication Tag*) | Valor gerado pela cifragem autenticada, usado para verificar integridade e autenticidade dos dados e dos AAD. |

## C

| Termo | Definição |
|---|---|
| **C4 Model** | Método de documentação arquitetural em quatro níveis: Contexto, *Containers*, *Components* e Código. Esta documentação usa os três primeiros. |
| **Cache** | Armazenamento temporário de respostas para reutilização, evitando novas requisições. |
| **Cache Entry** | Entidade única do modelo de dados: resposta cifrada + metadados operacionais. |
| **Cache Facade** | Ponto único de entrada público da biblioteca. |
| **Cache hit / miss** | Presença (*hit*) ou ausência (*miss*) de entrada válida no cache. |
| **Cache Orchestrator** | Componente que coordena o fluxo entre HTTP, política, serialização, criptografia, validação e persistência. |
| **Cache poisoning** | Ataque em que dados armazenados em cache são manipulados para serem servidos como legítimos. |
| **Cache Repository** | Abstração de persistência chave-valor das entradas de cache. |
| **CacheOrigin** | Enumeração da origem do resultado: `NETWORK`, `CACHE_LOCAL` ou `CACHE_FALLBACK`. |
| **CacheStrategy** | Enumeração das estratégias de acesso: `CACHE_FIRST`, `NETWORK_FIRST_FALLBACK_CACHE`, `NETWORK_ONLY`, `CACHE_ONLY`. |
| **Certificate Pinning** | Técnica que valida o certificado do servidor contra um certificado previamente conhecido, mitigando ataques *man-in-the-middle*. |
| **Cifragem / criptografia** | Transformação de dados em formato ilegível sem a chave apropriada. |
| **Cipher text** | Dados após cifragem. |
| **Contrato** | Interface que define responsabilidades e operações de um componente, sem fixar a implementação. |
| **Corrompido** | Estado de uma entrada cujo `auth_tag` não confere, indicando alteração ou corrupção. |

## D

| Termo | Definição |
|---|---|
| **Design Science Research (DSR)** | Método de pesquisa orientado à criação e avaliação de artefatos que resolvem problemas práticos. |
| **Defesa em profundidade** | Estratégia de múltiplas camadas de proteção independentes. |

## E

| Termo | Definição |
|---|---|
| **Expirado** | Estado de uma entrada cujo tempo de vida (`created_at + ttl_seconds`) foi ultrapassado. |
| **Estratégia de acesso** | Regra que define a ordem de consulta entre cache e API. |

## F

| Termo | Definição |
|---|---|
| **Fallback** | Uso de uma entrada válida do cache quando a requisição à API não pode ser concluída. |
| **Flutter** | Framework multiplataforma usado na prova de conceito e nos apps da STI/UFRN. |

## H

| Termo | Definição |
|---|---|
| **HTTPS / TLS** | Protocolo HTTP sobre TLS. É o **único** esquema aceito pela biblioteca (RNF-01). |
| **Housekeeping** | Rotina de limpeza de entradas expiradas ou inválidas (`clearExpired`). |

## I

| Termo | Definição |
|---|---|
| **Integridade** | Garantia de que os dados não foram alterados de forma não autorizada. |
| **Invalidação** | Remoção de entradas por expiração, alteração não autorizada ou ação explícita. |
| **iOS Keychain** | Mecanismo nativo do iOS para armazenar credenciais e chaves, com suporte a *Secure Enclave*. |
| **IV / Nonce** | Vetor de inicialização (*initialization vector*), valor **aleatório e único** por operação de cifragem. |

## J

| Termo | Definição |
|---|---|
| **Jailbreak** | Remoção de restrições do iOS pelo usuário, que reduz as garantias de segurança do dispositivo. |

## K

| Termo | Definição |
|---|---|
| **Key Management Module** | Componente que abstrai geração, recuperação, rotação e remoção de chaves. |
| **Key-value** | Modelo de armazenamento em que, dada uma chave, retorna-se o valor associado. |

## M

| Termo | Definição |
|---|---|
| **MASTG** (*Mobile Application Security Testing Guide*) | Guia OWASP com procedimentos de teste de segurança mobile. |
| **MASVS** (*Mobile Application Security Verification Standard*) | Padrão OWASP com requisitos de segurança mobile organizado em categorias. |
| **MASVS-CODE / CRYPTO / NETWORK / RESILIENCE / STORAGE** | Categorias do MASVS relevantes à arquitetura (qualidade de código, criptografia, rede, resiliência e armazenamento). |
| **Meu Campus / SIGAA Mobile** | Aplicativos da STI/UFRN usados como estudo de caso. |
| **Metadado** | Informação operacional da entrada (chave, datas, TTL, versão), em geral mantida em claro, mas autenticada via AAD. |
| **MobSF** (*Mobile Security Framework*) | Plataforma de análise estática e dinâmica de segurança de apps móveis. |
| **MITM** (*Man-in-the-middle*) | Ataque em que um intermediário intercepta ou altera a comunicação. |

## O

| Termo | Definição |
|---|---|
| **OWASP** | *Open Worldwide Application Security Project*. |
| **OWASP MAS** | Projeto *Mobile Application Security* do OWASP (inclui MASVS e MASTG). |

## P

| Termo | Definição |
|---|---|
| **PoC** (*Proof of Concept*) | Prova de conceito: biblioteca Flutter que materializa a arquitetura. |
| **Política de cache** | Conjunto de regras (TTL, sensibilidade, uso) associado a uma chave ou padrão de endpoint. |
| **Public Key Pinning** | Variante do *pinning* que valida a chave pública do certificado. |

## R

| Termo | Definição |
|---|---|
| **Root** | Acesso privilegiado (superusuário) em dispositivos Android, que reduz as garantias de segurança. |
| **Root Integrity Validator** | Componente que detecta indícios de root/jailbreak. |
| **RSL** (*Revisão Sistemática da Literatura*) | Estudo que embasou requisitos e decisões da arquitetura. |

## S

| Termo | Definição |
|---|---|
| **Schema version** | Versão do formato/algoritmo usada ao cifrar, permitindo evolução sem retrabalho. |
| **SDK Core** | *Container* que agrupa todos os componentes da biblioteca. |
| **Secure storage** | Armazenamento seguro fornecido pelo SO (Keystore/Keychain). |
| **Sensibilidade (dados)** | Classificação que determina se o dado exige proteção criptográfica. |
| **SweepReport** | Relatório de varredura: entradas verificadas, expiradas removidas e corrompidas removidas. |

## T

| Termo | Definição |
|---|---|
| **TTL** (*Time To Live*) | Tempo de validade de uma entrada, em segundos (`ttl_seconds`). |
| **TEE / StrongBox** | Ambientes de hardware seguro do Android para operações com chaves. |

## Abreviações dos identificadores de requisito

| Prefixo | Significado |
|---|---|
| **RF** | Requisito Funcional |
| **RNF** | Requisito Não Funcional (segurança) |
| **RA** | Requisito Arquitetural |

Veja o detalhamento em [requisitos.md](../02-requisitos/requisitos.md).
