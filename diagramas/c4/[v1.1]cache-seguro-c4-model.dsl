workspace "Biblioteca de Cache Seguro para Aplicacoes Mobile" "Modelo C4 (Context, Container, Component) de uma biblioteca agnostica de framework/tecnologia para cache seguro de respostas HTTP GET, em conformidade com a OWASP MASVS (Mobile Application Security Verification Standard)." {

    !identifiers flat

    model {

        # ===================== ATORES E SISTEMAS EXTERNOS =====================

        dev = person "Desenvolvedor Mobile" "Responsável por integrar a biblioteca em um app iOS ou Android"{
            
        }

        appMobile = softwareSystem "Aplicação Mobile (Host)" "Aplicativo iOS/Android que embarca a biblioteca como dependência e consome sua API pública." {
            tags "Externo"
        }

        backendApi = softwareSystem "API Backend" "Serviço REST/HTTP consumido pela aplicação; fonte dos dados retornados em JSON." {
            tags "Externo"
        }

        androidKeystore = softwareSystem "Android Keystore" "Provedor nativo do Android para geração e armazenamento de chaves em hardware seguro (TEE/StrongBox)." {
            tags "Externo,Seguranca"
        }

        iosKeychain = softwareSystem "iOS Keychain" "Provedor nativo do iOS para armazenamento seguro de credenciais e chaves." {
            tags "Externo,Seguranca"
        }

        # ===================== SISTEMA EM FOCO =====================

        cacheLib = softwareSystem "Biblioteca de Cache Seguro" "Biblioteca, em conformidade com a OWASP, responsável por realizar chamadas HTTP gerenciando o cache com segurança." {

            properties {
                "MASVS-NETWORK" "Exige HTTPS/TLS em toda chamada; suporta Certificate/Public Key Pinning configuravel pelo app host; falha de forma segura (fail-closed)."
                "MASVS-CRYPTO" "AES-256 (preferencialmente em modo autenticado, ex.: GCM) ou algoritmo simetrico de nivel de seguranca equivalente/superior; IV/nonce aleatorio e unico por operacao; nunca ECB."
                "MASVS-STORAGE" "A chave mestra nunca trafega em claro pela sandbox do app; uso obrigatorio de Android Keystore / iOS Keychain; dado em disco sempre cifrado."
                "MASVS-PRIVACY" "Cada entrada de cache e classificada obrigatoriamente como sensivel ou nao sensivel no momento da gravacao."
            }

            sdkCore = container "SDK Core" "Artefato único distribuído e integrado ao binário da aplicação" "Biblioteca / SDK" {

                facade = component "Cache Facade" "Ponto único de entrada para requisições à biblioteca. Abstraindo implementações." "Interface Publica (Facade Pattern)" {
                    tags "Core"
                    properties {
                        "Assinatura" "get<T>(endpoint, options: CacheOptions): Result<T> | post<T>(endpoint, body): Result<T> | put<T>(endpoint, body): Result<T> | delete<T>(endpoint): Result<T> | patch<T>(endpoint, body): Result<T>"
                        "CacheOptions" "strategy: CACHE_FIRST | NETWORK_FIRST_FALLBACK_CACHE | NETWORK_ONLY | CACHE_ONLY ; ttlOverride?: Duration ; sensitive: Boolean ; cacheKeyPattern: String"
                    }
                }

                httpClient = component "HTTP Client Module" "Executa as chamadas HTTP, aceitando exclusivamente esquema HTTPS e permite configurar Certificate Pinning." "Adaptador de Rede" {
                    tags "Rede"
                    properties {
                        "Assinatura" "execute(request: HttpRequest): HttpResponse | configurePinning(pins: List<PinConfig>): void"
                        "Restricao" "Somente esquema https://; URL http:// e rejeitada com InsecureConnectionException antes de qualquer tentativa de conexao."
                        "Pinning" "Fail-closed: mismatch do pin aborta a conexao (ex.: SSLPeerUnverifiedException) e nunca degrada para modo sem verificacao."
                    }
                }

                orchestrator = component "Cache Orchestrator" "Orquestra a comunicação entre os diversos componentes para o gerenciamento do cache." "Orquestrador (Strategy Pattern)" {
                    tags "Core"
                    properties {
                        "Assinatura" "resolve(request: GetRequest, options: CacheOptions): Result<T>"
                        "Regra" "POST/PUT/DELETE/PATCH nunca sao cacheados; sao encaminhados direto ao HTTP Client e podem, opcionalmente, invalidar entradas de cache relacionadas."
                    }
                }

                policyEngine = component "Cache Policy Engine" "Resolve a política de TTL, armazenamento e criptografia do cache. Com base em configurações do desenvolvedor e da API." "Motor de Politicas" {
                    tags "Core"
                    properties {
                        "Assinatura" "definePolicy(keyPattern: String, ttl: Duration, sensitive: Boolean): void | resolvePolicy(cacheKey: String): CachePolicy"
                    }
                }

                validator = component "Integrity and Expiration Validator" "Verifica se os dados dos cache estão expirados, com TTL expirado ou se esta corrompido/adulterado." "Validador" {
                    tags "Validação"
                    properties {
                        "Assinatura" "isExpired(entry: CacheEntry, policy: CachePolicy): Boolean | isCorrupted(entry: CacheEntry): Boolean"
                        "Integridade" "Padrao sugerido: HMAC-SHA-256 sobre o ciphertext, com chave derivada via Key Management Module (supera checksum simples, que nao detecta adulteracao intencional). Alternativas: tag de autenticacao nativa do AES-GCM (AEAD, dispensa HMAC separado) ou assinatura digital ECDSA quando o cache precisar ser verificado por outra parte confiavel."
                    }
                }

                validatorRoot = component "Root Integrity Validator" "Verifica se o app não está em modo root/jailbreak para evitar vazamento de dados" "Validador" {
                    tags "Validação"
                }

                cryptoEngine = component "Cryptography Engine" "Cifra e decifra os payloads com algoritmo AES-256-GCM AEAD ou de nível de segurança equivalente/superior, gerando também o nonce." "Motor Criptografico" {
                    tags "Seguranca"
                    properties {
                        "Assinatura" "encrypt(plainText: bytes, key: SecretKeyRef): EncryptedPayload | decrypt(payload: EncryptedPayload, key: SecretKeyRef): bytes | generateIV(): bytes"
                        "EncryptedPayload" "cipherText: bytes ; iv: bytes ; authTag?: bytes ; algorithmId: String"
                        "Algoritmo" "AES-256-GCM (autenticado, recomendado) ou AES-256-CBC + HMAC (encrypt-then-MAC); IV/nonce nunca reutilizado entre operacoes."
                    }
                }

                keyManager = component "Key Management Module" "Abstrai gerenciamento da chave mestra, delegando a persistência ao provedor seguro nativo da plataforma." "Gerenciador de Chaves (Abstracao de Keystore/Keychain)" {
                    tags "Seguranca"
                    properties {
                        "Assinatura" "generateKey(alias: String): KeyRef | getKey(alias: String): SecretKeyRef | rotateKey(alias: String): KeyRef | deleteKey(alias: String): void"
                        "Protecao" "Chave hardware-backed quando disponivel (StrongBox/TEE no Android, Secure Enclave no iOS); nao exportavel; acesso pode exigir dispositivo desbloqueado (kSecAttrAccessibleWhenUnlockedThisDeviceOnly / setUserAuthenticationRequired)."
                    }
                }

                serializer = component "Data Serializer and Classifier" "Converte o corpo JSON da resposta HTTP para representação binária a ser armazenada." "Serializador/Classificador" {
                    tags "Core"
                    properties {
                        "Assinatura" "toCacheable(json: String): CacheableData | fromCacheable(data: CacheableData): String"
                    }
                }

                repository = component "Cache Repository" "Salva e recupera o cache do armazenamento local do dispositivo." "Adaptador de Persistencia" {
                    tags "Persistência"
                    properties {
                        "Assinatura" "save(key: String, entry: CacheEntry): void | read(key: String): CacheEntry? | delete(key: String): void | clearExpired(): void"
                    }
                }
            }
        }

        # ===================== RELACIONAMENTOS =====================

        dev -> appMobile "Desenvolve o app e integra com biblioteca"
        dev -> facade "Configura politicas de cache, TTL, sensibilidade e pinning por endpoint."
        appMobile -> sdkCore "Invoca Requisições HTTP; Salva/Recupera chaves e credenciais; Solicita varredura de cache"
        appMobile -> facade "Invoca Requisições HTTP, credenciais e validações"
        facade -> httpClient "Encaminha diretamente POST/PUT/DELETE/PATCH (sem cache)"
        facade -> orchestrator "Encaminha GET informando configurações de Cache"
        facade -> orchestrator "Solicita varredura geral para validar integridade e expiração das entradas do cache"
        facade -> keyManager "Solicita armazenamento e recuperação segura de credenciais e/ou chaves"
        facade -> validatorRoot "Solicita verificação de modo root/jailbreak"
        orchestrator -> policyEngine "Solicita resolução de política de cache"
        orchestrator -> repository "Lê/escreve a entrada de cache (blob cifrado + metadados)"
        orchestrator -> validator "Solicita validação de validade e integridade de cache"
        orchestrator -> serializer "Solicita serialização/desserialização do corpo dos dados JSON"
        orchestrator -> cryptoEngine "Solicita operações de cifragem/decifragem e acesso as credenciais"
        orchestrator -> httpClient "Executa a chamada GET a rede (cache ausente/invalido/expirado ou estrategia NETWORK_FIRST)"
        validator -> cryptoEngine "Recalcula o codigo de integridade (HMAC/tag AEAD) para comparacao"
        cryptoEngine -> keyManager "Solicita a chave simétrica para a operação"
        keyManager -> androidKeystore "Gerencia chave em hardware seguro (build Android)"
        keyManager -> iosKeychain "Gerencia a chave em hardware seguro (build iOS)"
        httpClient -> backendApi "Executa requisições via HTTPS/TLS com Certificate Pinning"
    }

    views {

        systemContext cacheLib "01-SystemContext" "Visao de contexto da Biblioteca de Cache Seguro" {
            include *
            autoLayout lr
        }

        container cacheLib "02-Containers" "A biblioteca e distribuida como um unico artefato (SDK)" {
            include *
            autoLayout lr
        }

        component sdkCore "03-Components" "Decomposicao interna do SDK Core, com responsabilidades isoladas por modulo" {
            include *
            autoLayout lr
        }


dynamic sdkCore "04-DynamicCacheFirst" "Fluxo de leitura - estratégia CACHE_FIRST (cache válido ou recuperação pela rede)" {

    appMobile -> facade "GET /recurso (strategy = CACHE_FIRST)"

    facade -> orchestrator "resolve(endpoint, queryParams, options)"

    orchestrator -> cryptoEngine "Gera cacheKey a partir do endpoint e queryParams"

    cryptoEngine -> orchestrator "Retorna cacheKey"

    orchestrator -> repository "Busca entrada de cache (read)"

    repository -> orchestrator "Retorna CacheEntry"

    orchestrator -> validator "Verifica TTL, expiração e integridade da entrada"

    validator -> orchestrator "Retorna resultados das validações"

    orchestrator -> cryptoEngine "Decifra payload (decrypt)"

    cryptoEngine -> orchestrator "Retorna dados decifrados (rawBytes)"

    orchestrator -> serializer "Desserializa dados armazenados (fromCacheable)"

    serializer -> orchestrator "Retorna corpo JSON (jsonBody)"

    orchestrator -> facade "Retorna RequestResult (CacheOrigin.cacheLocal)"

    facade -> appMobile "Retorna resposta (origem: cache)"

    orchestrator -> httpClient "Executa GET via HTTPS (cache ausente ou inválido)"

    httpClient -> backendApi "GET https://... (TLS + Pinning)"

    backendApi -> httpClient "Retorna HttpResponse"

    httpClient -> orchestrator "Retorna resposta HTTP"

    orchestrator -> policyEngine "Resolve política de cache (resolvePolicy)"

    policyEngine -> orchestrator "Retorna CachePolicy"

    orchestrator -> serializer "Serializa resposta HTTP para armazenamento (toCacheable)"

    serializer -> orchestrator "Retorna CacheableData"

    orchestrator -> cryptoEngine "Cifra dados (encrypt)"

    cryptoEngine -> orchestrator "Retorna EncryptedPayload"

    orchestrator -> repository "Salva entrada de cache (save, quando policy.saveCache == true)"

    orchestrator -> facade "Retorna RequestResult (CacheOrigin.network)"

    facade -> appMobile "Retorna resposta (origem: rede)"

    autoLayout lr
}
 
    



dynamic sdkCore "05-DynamicNetworkFirstFallback" "Fluxo de leitura - estratégia NETWORK_FIRST_FALLBACK_CACHE (falha de rede)" {

    appMobile -> facade "GET /recurso (strategy = NETWORK_FIRST_FALLBACK_CACHE)"

    facade -> orchestrator "resolve(endpoint, queryParams, options)"

    orchestrator -> httpClient "Executa GET via HTTPS"

    httpClient -> backendApi "GET https://... (TLS + Pinning)"

    backendApi -> httpClient "Retorna exceção de rede (timeout, erro de conexão ou falha HTTP)"

    httpClient -> orchestrator "Propaga exceção de rede"

    orchestrator -> cryptoEngine "Gera cacheKey a partir do endpoint e queryParams"

    cryptoEngine -> orchestrator "Retorna cacheKey"

    orchestrator -> repository "Busca entrada de cache (read)"

    repository -> orchestrator "Retorna CacheEntry"

    orchestrator -> validator "Verifica TTL, expiração e integridade da entrada"

    validator -> orchestrator "Retorna resultados das validações"

    orchestrator -> policyEngine "Verifica se a estratégia permite utilizar cache expirado (allowStaleCache)"

    policyEngine -> orchestrator "Retorna permissão de uso do cache expirado"

    orchestrator -> cryptoEngine "Decifra payload (decrypt)"

    cryptoEngine -> orchestrator "Retorna dados decifrados (rawBytes)"

    orchestrator -> serializer "Desserializa dados armazenados (fromCacheable)"

    serializer -> orchestrator "Retorna corpo JSON (jsonBody)"

    orchestrator -> facade "Retorna RequestResult (CacheOrigin.cacheFallback)"

    facade -> appMobile "Retorna resposta (origem: cache/fallback)"

    autoLayout lr
}


dynamic sdkCore "06-DynamicSaveCache" "Fluxo de gravação - obtenção dos dados pela rede e armazenamento seguro em cache (Ex: Android)" {
    appMobile -> facade "Solicita HTTP GET"
    facade -> orchestrator "Encaminha requisição"

    orchestrator -> httpClient "Solicita GET via HTTPS"
    httpClient -> backendApi "Executa GET https://... (TLS + Pinning)"
    backendApi -> httpClient "Retorna resposta HTTP 200 + JSON"
    httpClient -> orchestrator "Retorna resposta HTTP"
    
    orchestrator -> policyEngine "Envia dados da API e configurções de estrtégias"
    policyEngine -> orchestrator "Retorna política de TLL, Save, MaxStorage e se há dados sensíveis"


    orchestrator -> serializer "Solicita serialização de dados"
    serializer -> orchestrator "Retorna dados JSON serializados"

    orchestrator -> cryptoEngine "Solicita cifragem do payload"
    cryptoEngine -> keyManager "Solicita chave simétrica via SO"
    keyManager -> androidKeystore "Acessa estrutura do SO Android"
    keyManager -> cryptoEngine "Retorna chave e referência"
    cryptoEngine -> orchestrator "Retorna payload cifrado + nonce + authTag"

    orchestrator -> repository "Persiste entrada de cache cifrada + metadados"
    repository -> orchestrator "Confirma armazenamento"

    orchestrator -> facade "Retorna resposta obtida da rede"
    facade -> appMobile "Retorna informação vinda do orchestrator"

    autoLayout lr

}

        styles {
            element "Person" {
                shape Person
                color #000000
            }
            element "Software System" {
                background #1168bd
                color #ffffff
            }
            element "Container" {
                background #438dd5
                color #ffffff
            }
            element "Externo" {
                background #999999
                color #ffffff
            }
            element "Core" {
                background #438dd5
                color #ffffff
            }
            element "Rede" {
                background #2e86c1
                color #ffffff
            }
            element "Seguranca" {
                background #c0392b
                color #ffffff
            }
            element "Validação" {
                background #8e44ad
                color #ffffff
            }
            element "Persistência" {
                background #1e8449
                color #ffffff
                shape Cylinder
            }
            relationship "Opcional" {
                style dashed
                color #999999
            }
        }
    }

}