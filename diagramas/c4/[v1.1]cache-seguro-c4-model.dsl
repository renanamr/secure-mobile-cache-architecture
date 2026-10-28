workspace "Biblioteca de Cache Seguro para Aplicacoes Mobile" "Modelo C4 (Context, Container, Component) de uma biblioteca agnostica de framework/tecnologia para cache seguro de respostas HTTP GET, em conformidade com a OWASP MASVS (Mobile Application Security Verification Standard)." {

    !identifiers flat

    model {

        # ===================== ATORES E SISTEMAS EXTERNOS =====================

        dev = person "Desenvolvedor Mobile" "Responsável por integrar a biblioteca em um app iOS ou Android"{
            
        }

        appMobile = softwareSystem "Aplicacao Mobile (Host)" "Aplicativo iOS/Android que embarca a biblioteca como dependencia e consome sua API publica." {
            tags "Externo"
        }

        backendApi = softwareSystem "API Backend" "Servico REST/HTTP consumido pela aplicacao; fonte de verdade dos dados retornados em JSON." {
            tags "Externo"
        }

        androidKeystore = softwareSystem "Android Keystore" "Provedor nativo do Android para geracao e armazenamento de chaves em hardware seguro (TEE/StrongBox)." {
            tags "Externo,Seguranca"
        }

        iosKeychain = softwareSystem "iOS Keychain" "Provedor nativo do iOS para armazenamento seguro de credenciais e chaves, com suporte a Secure Enclave." {
            tags "Externo,Seguranca"
        }

        # ===================== SISTEMA EM FOCO =====================

        cacheLib = softwareSystem "Biblioteca de Cache Seguro" "Biblioteca, em conformidade com a OWASP, responsável por realizar chamadas HTTP, cachear com seguranca respostas de GET e validar integridade/expiração." {

            properties {
                "MASVS-NETWORK" "Exige HTTPS/TLS em toda chamada; suporta Certificate/Public Key Pinning configuravel pelo app host; falha de forma segura (fail-closed)."
                "MASVS-CRYPTO" "AES-256 (preferencialmente em modo autenticado, ex.: GCM) ou algoritmo simetrico de nivel de seguranca equivalente/superior; IV/nonce aleatorio e unico por operacao; nunca ECB."
                "MASVS-STORAGE" "A chave mestra nunca trafega em claro pela sandbox do app; uso obrigatorio de Android Keystore / iOS Keychain; dado em disco sempre cifrado."
                "MASVS-PRIVACY" "Cada entrada de cache e classificada obrigatoriamente como sensivel ou nao sensivel no momento da gravacao."
            }

            sdkCore = container "SDK Core" "Artefato único distribuído e integrado ao binário da aplicação (biblioteca estatica/dinamica)" "Biblioteca / SDK" {

                facade = component "Cache Facade" "Ponto unico de entrada publico da biblioteca. Expoe as 5 operacoes HTTP e recebe, a cada chamada, a estrategia de cache desejada pelo desenvolvedor." "Interface Publica (Facade Pattern)" {
                    tags "Core"
                    properties {
                        "Assinatura" "get<T>(endpoint, options: CacheOptions): Result<T> | post<T>(endpoint, body): Result<T> | put<T>(endpoint, body): Result<T> | delete<T>(endpoint): Result<T> | patch<T>(endpoint, body): Result<T>"
                        "CacheOptions" "strategy: CACHE_FIRST | NETWORK_FIRST_FALLBACK_CACHE | NETWORK_ONLY | CACHE_ONLY ; ttlOverride?: Duration ; sensitive: Boolean ; cacheKeyPattern: String"
                    }
                }

                httpClient = component "HTTP Client Module" "Executa as chamadas HTTP GET/POST/PUT/DELETE/PATCH. Aceita exclusivamente esquema HTTPS e recusa qualquer URL em HTTP puro. Permite configurar Certificate/Public Key Pinning." "Adaptador de Rede" {
                    tags "Rede"
                    properties {
                        "Assinatura" "execute(request: HttpRequest): HttpResponse | configurePinning(pins: List<PinConfig>): void"
                        "Restricao" "Somente esquema https://; URL http:// e rejeitada com InsecureConnectionException antes de qualquer tentativa de conexao."
                        "Pinning" "Fail-closed: mismatch do pin aborta a conexao (ex.: SSLPeerUnverifiedException) e nunca degrada para modo sem verificacao."
                    }
                }

                orchestrator = component "Cache Orchestrator" "Aplica cache somente para GET. Decide, por chamada, entre CACHE_FIRST e NETWORK_FIRST_FALLBACK_CACHE, coordenando Policy Engine, Repository, Validator, Cryptography Engine e HTTP Client." "Orquestrador (Strategy Pattern)" {
                    tags "Core"
                    properties {
                        "Assinatura" "resolve(request: GetRequest, options: CacheOptions): Result<T>"
                        "Regra" "POST/PUT/DELETE/PATCH nunca sao cacheados; sao encaminhados direto ao HTTP Client e podem, opcionalmente, invalidar entradas de cache relacionadas."
                    }
                }

                policyEngine = component "Cache Policy Engine" "Define e resolve, por chave/padrao de endpoint, o TTL e a classificacao de sensibilidade configurados pelo desenvolvedor." "Motor de Politicas" {
                    tags "Core"
                    properties {
                        "Assinatura" "definePolicy(keyPattern: String, ttl: Duration, sensitive: Boolean): void | resolvePolicy(cacheKey: String): CachePolicy"
                    }
                }

                validator = component "Integrity and Expiration Validator" "Verifica, antes de qualquer retorno de cache, se a entrada esta expirada (TTL vs timestamp) e se esta corrompida/adulterada (codigo de integridade)." "Validador" {
                    tags "Validacao"
                    properties {
                        "Assinatura" "isExpired(entry: CacheEntry, policy: CachePolicy): Boolean | isCorrupted(entry: CacheEntry): Boolean"
                        "Integridade" "Padrao sugerido: HMAC-SHA-256 sobre o ciphertext, com chave derivada via Key Management Module (supera checksum simples, que nao detecta adulteracao intencional). Alternativas: tag de autenticacao nativa do AES-GCM (AEAD, dispensa HMAC separado) ou assinatura digital ECDSA quando o cache precisar ser verificado por outra parte confiavel."
                    }
                }

                validatorRoot = component "Root Integrity Validator" "Verifica se o app não está em modo root/jailbreak para evitar vazamento de dados" "Validador" {
                    tags "Validacao"
                }

                cryptoEngine = component "Cryptography Engine" "Cifra e decifra os payloads com algoritmo simetrico AES (minimo AES-256) ou de nivel de seguranca equivalente/superior, gerando IV/nonce aleatorio e unico a cada operacao." "Motor Criptografico" {
                    tags "Seguranca"
                    properties {
                        "Assinatura" "encrypt(plainText: bytes, key: SecretKeyRef): EncryptedPayload | decrypt(payload: EncryptedPayload, key: SecretKeyRef): bytes | generateIV(): bytes"
                        "EncryptedPayload" "cipherText: bytes ; iv: bytes ; authTag?: bytes ; algorithmId: String"
                        "Algoritmo" "AES-256-GCM (autenticado, recomendado) ou AES-256-CBC + HMAC (encrypt-then-MAC); IV/nonce nunca reutilizado entre operacoes."
                    }
                }

                keyManager = component "Key Management Module" "Abstrai geracao, armazenamento e recuperacao da chave mestra, delegando a persistencia ao provedor seguro nativo da plataforma, sem nunca expor o material bruto da chave a camada de aplicacao." "Gerenciador de Chaves (Abstracao de Keystore/Keychain)" {
                    tags "Seguranca"
                    properties {
                        "Assinatura" "generateKey(alias: String): KeyRef | getKey(alias: String): SecretKeyRef | rotateKey(alias: String): KeyRef | deleteKey(alias: String): void"
                        "Protecao" "Chave hardware-backed quando disponivel (StrongBox/TEE no Android, Secure Enclave no iOS); nao exportavel; acesso pode exigir dispositivo desbloqueado (kSecAttrAccessibleWhenUnlockedThisDeviceOnly / setUserAuthenticationRequired)."
                    }
                }

                serializer = component "Data Serializer and Classifier" "Converte o corpo JSON da resposta HTTP para/de representacao binaria canonica e anexa os metadados de cache (chave, sensibilidade, timestamp), sem nunca persistir o JSON em claro." "Serializador/Classificador" {
                    tags "Core"
                    properties {
                        "Assinatura" "toCacheable(json: String, sensitive: Boolean): CacheableData | fromCacheable(data: CacheableData): String"
                    }
                }

                repository = component "Cache Repository" "Persiste e recupera, no armazenamento local do dispositivo, apenas os blobs ja cifrados e seus metadados; nunca grava dado em claro em disco." "Adaptador de Persistencia" {
                    tags "Persistencia"
                    properties {
                        "Assinatura" "save(key: String, entry: CacheEntry): void | read(key: String): CacheEntry? | delete(key: String): void | clearExpired(): void"
                    }
                }
            }
        }

        # ===================== RELACIONAMENTOS =====================

        dev -> appMobile "Desenvolve o app e integra com biblioteca"
        dev -> facade "Configura politicas de cache, TTL, sensibilidade e pinning por endpoint."
        appMobile -> facade "Invoca Requisições HTTP; Salva/Recupera chaves e credenciais; Solicita verificação de expiração e integridade de cache"
        facade -> httpClient "Encaminha diretamente POST/PUT/DELETE/PATCH (sem cache)"
        facade -> orchestrator "Encaminha GET informando CacheOptions (estrategia, TTL, sensibilidade)"
        facade -> orchestrator "Solicita varredura geral para validar integridade e expiração das entradas do cache" {
            tags "Opcional"
        }
        facade -> keyManager "Solicita armazenamento e recuperação segura de credenciais e/ou chaves"
        appMobile -> validatorRoot "Solicita verificação de modo root/jailbreak"
        orchestrator -> policyEngine "Resolve TTL e sensibilidade da chave de cache"
        orchestrator -> repository "Le/escreve a entrada de cache (blob cifrado + metadados)"
        orchestrator -> validator "Solicita validacao de expiracao e integridade da entrada"
        orchestrator -> serializer "Serializa/desserializa o corpo JSON e aplica a classificacao de sensibilidade"
        orchestrator -> cryptoEngine "Solicita cifragem (ao salvar) ou decifragem (ao ler) do payload"
        orchestrator -> httpClient "Executa a chamada GET a rede (cache ausente/invalido/expirado ou estrategia NETWORK_FIRST)"
        validator -> cryptoEngine "Recalcula o codigo de integridade (HMAC/tag AEAD) para comparacao"
        cryptoEngine -> keyManager "Solicita a chave simetrica para a operacao (nunca manipula o material bruto)"
        keyManager -> androidKeystore "Gera/armazena/recupera a chave em hardware seguro (build Android)"
        keyManager -> iosKeychain "Gera/armazena/recupera a chave em hardware seguro (build iOS)"
        httpClient -> backendApi "Executa requisicoes via HTTPS/TLS com Certificate/Public Key Pinning"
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

dynamic sdkCore "04-DynamicCacheFirst" "Fluxo de leitura - estratégia CACHE_FIRST (cache válido)" {
    appMobile -> facade "GET /recurso (strategy = CACHE_FIRST)"
    facade -> orchestrator "Encaminha leitura"
    orchestrator -> policyEngine "Resolve TTL/sensibilidade da chave"
    orchestrator -> repository "Busca entrada de cache existente"
    orchestrator -> validator "Valida expiração e integridade"
    validator -> cryptoEngine "Recalcula código de integridade"
    orchestrator -> cryptoEngine "Decifra o payload"
    cryptoEngine -> keyManager "Recupera a chave simétrica"
    orchestrator -> serializer "Reconstrói o JSON a partir dos dados decifrados"
    orchestrator -> facade "Retorna dado do cache"
    facade -> appMobile "Retorna resposta (origem: cache)"
    autoLayout lr
}  
    

dynamic sdkCore "05-DynamicNetworkFirstFallback" "Fluxo de leitura - estratégia NETWORK_FIRST_FALLBACK_CACHE (falha de rede)" {
    appMobile -> facade "GET /recurso (strategy = NETWORK_FIRST_FALLBACK_CACHE)"
    facade -> orchestrator "Encaminha leitura"
    orchestrator -> httpClient "Executa GET via HTTPS"
    httpClient -> backendApi "GET https://... (TLS + Pinning)"
    backendApi -> httpClient "Timeout / erro de rede / 5xx"
    httpClient -> orchestrator "Propaga falha de rede"
    orchestrator -> repository "Busca cache local como fallback"
    orchestrator -> validator "Valida expiração e integridade do cache de fallback"
    orchestrator -> cryptoEngine "Decifra o payload de fallback"
    orchestrator -> facade "Retorna dado do cache (fallback)"
    facade -> appMobile "Retorna resposta (origem: cache/fallback)"
    autoLayout lr
}

dynamic sdkCore "06-DynamicSaveCache" "Fluxo de gravação - obtenção dos dados pela rede e armazenamento seguro em cache" {
    appMobile -> facade "GET /recurso (strategy = NETWORK_FIRST)"
    facade -> orchestrator "Encaminha leitura"

    orchestrator -> policyEngine "Resolve TTL e sensibilidade da chave"
    orchestrator -> httpClient "Executa GET via HTTPS"
    httpClient -> backendApi "GET https://... (TLS + Pinning)"
    backendApi -> httpClient "Retorna resposta HTTP 200 + JSON"
    httpClient -> orchestrator "Retorna resposta HTTP"

    orchestrator -> serializer "Serializa e classifica os dados"
    serializer -> orchestrator "Retorna dados serializados + metadados de cache"

    orchestrator -> cryptoEngine "Solicita cifragem do payload"
    cryptoEngine -> keyManager "Recupera a chave simétrica"
    keyManager -> cryptoEngine "Retorna referência da chave"
    cryptoEngine -> orchestrator "Retorna payload cifrado + IV/nonce + authTag"

    orchestrator -> repository "Persiste entrada de cache cifrada + metadados"
    repository -> orchestrator "Confirma armazenamento"

    orchestrator -> facade "Retorna resposta obtida da rede"
    facade -> appMobile "Retorna resposta (origem: rede)"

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
            element "Validacao" {
                background #8e44ad
                color #ffffff
            }
            element "Persistencia" {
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
