# Propósito e Escopo

## 1. Propósito

Este documento descreve **por que** a arquitetura de cache HTTP seguro existe, **o que** ela pretende resolver e **até onde** vai o seu escopo.

O propósito da arquitetura é fornecer um **modelo de referência** para a construção de bibliotecas de cache HTTP seguro em aplicações móveis, permitindo que equipes de desenvolvimento ganhem desempenho (menor latência, menos tráfego e menos requisições) **sem comprometer a segurança** dos dados armazenados localmente.

## 2. Contexto e problema

### 2.1 Contexto

Aplicações móveis dependem de comunicação constante com servidores. Em redes instáveis ou de alta latência, o cache HTTP é uma estratégia comum para melhorar a percepção de desempenho. Em contrapartida, os dados em cache ficam persistidos no dispositivo e podem:

- conter **informações sensíveis** sem proteção adequada;
- sofrer **alterações não autorizadas** (*cache poisoning*);
- ser **reutilizados após a validade**.

### 2.2 Problemas identificados

| # | Problema | Consequência |
|---|---|---|
| 1 | Segurança tratada tardiamente no ciclo de desenvolvimento | Aumento de vulnerabilidades |
| 2 | Uso de bibliotecas de terceiros acopladas ao framework | Dependência, risco de descontinuação e riscos adicionais de segurança |
| 3 | Ausência de arquitetura que integre armazenamento seguro, integridade, expiração e fluxo de rede | Lacuna na literatura (poucos trabalhos diretamente relacionados) |
| 4 | Soluções de segurança atreladas a um framework específico | Obsolescência quando a estratégia tecnológica muda |


## 3. Pergunta norteadora

> *Como conceber um modelo arquitetural para o gerenciamento seguro de cache HTTP em aplicações móveis, seguindo as diretrizes do OWASP e sem criar dependência de frameworks e bibliotecas específicas?*

## 4. Objetivos

### 4.1 Objetivo geral

Possibilitar o desenvolvimento de um modelo arquitetural para o gerenciamento seguro de cache HTTP em aplicações móveis, fundamentado nas boas práticas e critérios do **OWASP MASVS**, visando reduzir vulnerabilidades relacionadas ao armazenamento e ao tratamento de dados em cache. Assim, qualquer desenvolvedor poderá gerar sua própria biblioteca de cache seguro para dispositivos móveis

### 4.2 Objetivos específicos

1. Definir **requisitos e princípios de segurança** para o gerenciamento de cache HTTP.
2. Projetar o **modelo arquitetural** (componentes, responsabilidades, mecanismos de proteção, fluxo de dados e diretrizes independentes de tecnologia).
3. Disponibilizar uma implementação de referência com base na arquitetura.
4. Definir modelos de testes para validar ferramenta desenvolvida.
5. Disponibilizar projeto Open Source que pode ser evoluído pela comunidade.


## 5. Escopo

### 5.1 Dentro do escopo

- Arquitetura **agnóstica a framework e linguagem** para cache HTTP seguro em mobile (Android e iOS).
- Cache de respostas de requisições **GET**, com suporte aos métodos **POST, PUT, PATCH e DELETE** na camada de comunicação.
- **Criptografia autenticada** dos dados em cache, com gestão de chaves delegada a mecanismos seguros da plataforma.
- **Validação de integridade e expiração**, invalidação e remoção de entradas.
- **Estratégias de acesso** (cache primeiro, rede primeiro com *fallback*, somente rede, somente cache).
- **Comunicação segura** (HTTPS obrigatório e *Certificate/Public Key Pinning*).
- Armazenamento seguro de credenciais e **detecção de root/jailbreak**.
- Modelo de dados da entrada de cache, contratos de componentes e fluxos de processamento.
- Estratégia de **validação via OWASP MASVS/MASTG**.

### 5.2 Fora do escopo

- Segurança do **backend/API** (autenticação, autorização e regras de negócio no servidor).
- Cache em camadas de **rede intermediárias** (CDN, proxies, cache de servidor).
- Garantia de segurança em dispositivos **comprometidos**: a arquitetura apenas **detecta** e aplica a política definida (ver RF-15).
- Mecanismos de **sincronização offline** complexos (ex.: resolução de conflitos de escrita).
- Substituição de bancos de dados relacionais ou NoSQL de uso geral na aplicação (o repositório do cache é um armazenamento **chave-valor** dedicado).

### 5.3 Premissas

- O app host usa **HTTPS** para falar com as APIs.
- A plataforma oferece **Android Keystore** e/ou **iOS Keychain**.
- O desenvolvedor classifica a **sensibilidade** dos dados e define **TTL** por endpoint ou padrão de chave.

## 6. Público-alvo

| Público | Uso esperado |
|---|---|
| Arquitetos e desenvolvedores mobile | Implementar a arquitetura em sua tecnologia |
| Pesquisadores | Avaliar, reproduzir e estender o modelo |
| Profissionais de segurança | Auditar a solução com base no MASVS/MASTG |

## 7. Artefatos e entregáveis

| Artefato | Estado |
|---|---|
| Requisitos (funcionais, segurança e arquiteturais) | Definidos |
| Descrição de casos de uso | Em andamento |
| Modelo arquitetural (C4, classes, dados, fluxos) | Definido |
| Descrição de decissões arquiteturais | Em andamento |
| Bibliotecas Flutter e React Native (PoCs) | A implementar |
| Relatório de avaliação (MASVS/MASTG, MobSF, desempenho) | A produzir |
| Modelo de testes da arquitetura | A produzir |
| Publicação no GitHub | Planejada |

## 8. Critérios de sucesso
- Os **requisitos obrigatórios** (RNF e RA) são atendidos pela implementação de referência.
- Os testes baseados no MASTG demonstram que dados **não ficam em texto claro**, adulterações são **detectadas** e entradas expiradas/corrompidas **não são reutilizadas**.
- A integração **não degrada** significativamente o desempenho e **reduz** o número de requisições às APIs.
- A arquitetura permanece válida mesmo com a **troca de framework ou biblioteca**.

## 9. Documentos relacionados

- [Glossário](glossario.md)
- [Requisitos](../02-requisitos/requisitos.md)
- [Visão geral da arquitetura](../03-arquitetura/visao_geral.md)
