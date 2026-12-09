# Secure Mobile Cache Architeture

> Modelo arquitetural **independente de tecnologia** para o gerenciamento seguro de cache HTTP em aplicações móveis, fundamentado nas diretrizes do **OWASP MAS** (MASVS e MASTG).

![Status](https://img.shields.io/badge/status-Em%20avaliação-yellow)
![Tipo](https://img.shields.io/badge/tipo-Arquitetura%20de%20refer%C3%AAncia-blue)
![Base](https://img.shields.io/badge/base-OWASP%20MASVS-orange)
![PoC](https://img.shields.io/badge/PoC-Flutter-02569B)
![PoC](https://img.shields.io/badge/PoC-React_Native-02569B)
![Licença](https://img.shields.io/badge/licença-Apache%202.0-green)


## Sumário

- [Sobre o projeto](#sobre-o-projeto)
- [Por que esta arquitetura?](#por-que-esta-arquitetura)
- [Principais características](#principais-características)
- [Visão rápida](#visão-rápida)
- [Documentação](#documentação)
- [Testes e validação](#testes-e-validação)
- [Avaliação e validação](#avaliação-e-validação)
- [Estrutura do repositório](#estrutura-do-repositório)
- [Licença](#licença)
- [Como contribuir](#como-contribuir)


## Sobre o projeto

O cache HTTP reduz latência, consumo de rede e número de requisições em apps móveis. Porém, armazenar respostas localmente pode expor dados sensíveis, permitir adulteração (*cache poisoning*) ou reutilizar dados após sua validade.

Este repositório documenta uma **arquitetura de referência** para construir **bibliotecas de cache HTTP seguro** para dispositivos móveis. A arquitetura define **componentes, responsabilidades, contratos, fluxos e requisitos de segurança**, sem acoplar a solução a um framework ou biblioteca específica.

## Por que esta arquitetura?

| Problema observado | Resposta da arquitetura |
|---|---|
| Dados sensíveis persistidos em texto claro | Criptografia autenticada (AES-GCM) antes da persistência |
| Entradas adulteradas ou reutilizadas após expirar | `AuthTag` + metadados como **AAD** + verificação de TTL |
| Dependência de plugins de terceiros, sujeitos a descontinuação | Contratos e abstrações independentes de framework |
| Segurança tratada apenas no fim do projeto | Requisitos de segurança definidos desde a concepção, baseados no OWASP MASVS |
| Chaves armazenadas junto aos dados | Chaves delegadas ao **Android Keystore** / **iOS Keychain** |

## Principais características

- 🔒 **Confidencialidade e integridade** com AES-GCM (AEAD), IV aleatório e `AuthTag`.
- 🧩 **Modular**, com separação clara de responsabilidades (HTTP, política, orquestração, criptografia, chaves, persistência).
- 🔌 **Agnóstica a tecnologia**: contratos implementáveis em Flutter, nativo (Kotlin/Java, Swift) ou outros.
- 📱 **Adaptadores por plataforma** para Keystore, Keychain e detecção de root/jailbreak.
- 🌐 **Segurança de rede**: HTTPS obrigatório e suporte a *Certificate/Public Key Pinning*.
- ♻️ **Ciclo de vida controlado**: validação, expiração, invalidação e remoção de entradas.
- 🎛️ **Estratégias de acesso configuráveis**: `CACHE_FIRST`, `NETWORK_FIRST_FALLBACK_CACHE`, `NETWORK_ONLY`, `CACHE_ONLY`.

## Visão rápida

```mermaid
flowchart LR
    APP[Aplicação Mobile] --> FACADE[Cache Facade]
    FACADE --> ORCH[Cache Orchestrator]
    ORCH --> POL[Cache Policy Engine]
    ORCH --> HTTP[HTTP Client Module]
    ORCH --> SER[Data Serializer]
    ORCH --> CRY[Cryptography Engine]
    ORCH --> VAL[Integrity and Expiration Validator]
    ORCH --> REPO[(Cache Repository)]
    VAL --> CRY
    CRY --> KEY[Key Management Module]
    KEY --> KS[Android Keystore / iOS Keychain]
    HTTP --> API[API Backend]
    FACADE --> ROOT[Root Integrity Validator]
```

## Documentação

| Seção | Documento | Descrição |
|---|---|---|
| 01 – Introdução | [Propósito e escopo](docs/01-indrotucao/1.1-proposito_escopo.md) | Problema, objetivos, escopo e contexto |
| 01 – Introdução | [Glossário](docs/01-indrotucao/1.0-glossario.md) | Termos e siglas usados na documentação |
| 02 – Requisitos | [Requisitos](docs/02-requisitos/2.1-requisitos.md) | Requisitos funcionais, de segurança e arquiteturais |
| 02 – Requisitos | [Casos de uso](docs/02-requisitos/2.2-caso_uso.md) | Casos de uso esperados pela biblioteca |
| 03 – Arquitetura | [Visão geral](docs/03-arquitetura/3.1-visao_geral.md) | Princípios, camadas, decisões e avaliação |
| 03 – Arquitetura | [Contexto (C4)](docs/03-arquitetura/3.2-contexto.md) | Diagramas de Contexto e Containers |
| 03 – Arquitetura | [Componentes](docs/03-arquitetura/3.3-componentes.md) | Componentes, contratos, modelo de dados e fluxos |
| 03 – Arquitetura | [Classes](docs/03-arquitetura/3.4-classes.md) | Classes, interfaces e modelos da arquitetura |
| 03 – Arquitetura | [Estratégias de cache](docs/03-arquitetura/3.5-estrategias.md) | Fluxos das estratégias de acesso ao cache |
| 03 – Arquitetura | [Armazenamento](docs/03-arquitetura/3.6-armazenamento.md) | Modelo de dados e persistência do cache |
| 03 – Arquitetura | [Casos de uso aplicados](docs/03-arquitetura/3.7-caso_uso_modulos.md) | Casos de uso associados aos módulos da arquitetura |
| 04 – Testes | [Visão geral e métodos](docs/04-testes/4.1-testes.md) | Estratégia, pirâmide de testes, integração, mocks e critérios de evidência |
| 04 – Testes | [Testes unitários](docs/04-testes/4.2-testes_unitarios.md) | Casos derivados das interfaces e dos modelos, com entradas, limites e exceções |
| 04 – Testes | [Testes OWASP](docs/04-testes/4.3-testes_owasp.md) | Validação MASVS/MASTG em dispositivos e registro de evidências |
| 04 – Testes | [Testes ponta a ponta](docs/04-testes/4.4-testes_e2e.md) | Cenários em aplicativo real: funcionamento, segurança, robustez e desempenho |
| 04 – Testes | [Critérios de qualidade](docs/04-testes/4.5-criterios_qualidade.md) | Cobertura, portões de qualidade, definição de pronto e rastreabilidade |
| 04 – Testes | [Conformidade arquitetural](docs/04-testes/4.6-conformidade_arquitetural.md) | Dependências, contratos, visibilidade e execução dos fluxos esperados |

> **Leitura sugerida:** Propósito e escopo → Glossário → Requisitos → Casos de uso → Visão geral → Contexto → Componentes → Classes → Estratégias de cache → Armazenamento → Casos de uso aplicados → Modelo de testes → Validação OWASP.


## Testes e validação

A documentação de testes descreve como verificar a arquitetura em diferentes níveis:

- **Testes unitários:** contratos e modelos isolados, técnicas de limite, exceção e segurança.
- **Testes de integração e contrato:** implementações reais de repositório, TLS, cofres de plataforma e adaptadores.
- **Testes ponta a ponta:** comportamento em aplicativo real, em emuladores e dispositivos físicos.
- **Testes OWASP:** aceitação baseada em MASVS e MASTG, com evidências registradas por cenário.
- **Conformidade arquitetural:** regras verificáveis sobre pacotes, dependências, interfaces e fluxos.
- **Critérios de qualidade:** cobertura, padrão de integração contínua e matriz de rastreabilidade requisito × teste.

Os critérios bloqueantes incluem dados sensíveis sem criptografia, entradas adulteradas, tráfego HTTP, senhas fixas no código e violações das dependências arquiteturais.

## Avaliação e validação

A validação segue o **OWASP MASVS** (requisitos) e o **OWASP MASTG** (procedimentos de teste), apoiada pelo **MobSF**:

- `MASVS-NETWORK`, `MASVS-STORAGE`, `MASVS-CRYPTO`, `MASVS-RESILIENCE` e, na implementação, `MASVS-CODE`.
- Cenários de ciclo de vida: cache inexistente, válido, expirado, corrompido, metadados inválidos, falha na recuperação e exclusão.
- Métricas em uso real: tempo de resposta, quantidade de requisições, consumo de rede/energia e experiência percebida.
- Evidências padronizadas para testes OWASP e ponta a ponta, incluindo requisitos avaliados, pré-condições, passos, resultado observado e classificação.

## Estrutura do repositório

```text
arquitetura/
├── README.md
├── LICENSE
└── docs/
    ├── 01-indrotucao/
    │   ├── 1.1-proposito_escopo.md
    │   └── 1.0-glossario.md
    ├── 02-requisitos/
    │   ├── 2.1-requisitos.md
    │   └── 2.2-caso_uso.md
    ├── 03-arquitetura/
    │   ├── 3.1-visao_geral.md
    │   ├── 3.2-contexto.md
    │   ├── 3.3-componentes.md
    │   ├── 3.4-classes.md
    │   ├── 3.5-estrategias.md
    │   ├── 3.6-armazenamento.md
    │   └── 3.7-caso_uso_modulos.md
    └── 04-testes/
        ├── 4.1-testes.md
        ├── 4.2-testes_unitarios.md
        ├── 4.3-testes_owasp.md
        ├── 4.4-testes_e2e.md
        ├── 4.5-criterios_qualidade.md
        └── 4.6-conformidade_arquitetural.md
```

## Licença

Este projeto é distribuído sob a **Apache License 2.0**. Consulte o arquivo [LICENSE](LICENSE) para os termos completos.


## Como contribuir

Contribuições são bem-vindas: sugestões de melhoria da arquitetura, implementações em outras tecnologias, casos de teste e revisões de segurança.

1. Abra uma *issue* descrevendo a proposta ou o problema.
2. Faça um *fork* e crie uma *branch* descritiva.
3. Envie um *pull request* referenciando os requisitos afetados (ex.: `RNF-03`, `RA-04`).
