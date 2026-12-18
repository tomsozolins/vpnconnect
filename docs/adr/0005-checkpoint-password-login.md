# Login por senha no Engine Check Point, com o OTP pedido no meio do login

**Status:** aceito. Substitui, no [ADR 0004](0004-engine-trait-and-checkpoint-engine.md), o trecho do escopo que deixava de fora o login por senha, OTP e desafio em vários passos; o resto do 0004 continua valendo.

O gateway Check Point da PMDF oferece o túnel SSL, mas nenhuma opção de login pelo IdP: só usuário e senha, seguidos de um código que o gateway manda ao e-mail corporativo. O Engine recusava esse Profile antes de qualquer login. Decidimos aceitar `auth: password` no Check Point e tratar o código como um OTP que o gateway pede no meio do login.

- **O Profile Check Point escolhe o método.** `saml` (o padrão, como antes) ou `password`, com usuário e senha no Keychain, como no Fortinet. `otp_required` não vale para o Check Point: o código não existe antes do login, porque o gateway só o envia depois de aceitar a senha.
- **O OTP chega por um estado e um comando do Helper.** A trait de Engine ganha a espera `Waiting::Otp`, com o texto do gateway e um canal de resposta. A sessão a anuncia como `waiting-otp` (com `prompt`) e guarda o canal; o comando `otp`, de qualquer cliente, entrega o código e volta a sessão a `connecting`. A trait não muda de forma: o Engine continua sem a sessão conhecer o desafio.
- **GUI e CLI são clientes iguais da espera.** A GUI mostra o diálogo de OTP com o texto do gateway enquanto o estado for `waiting-otp`, e traz a janela à frente se o connect saiu da tray. A CLI imprime o texto na stderr e segue esperando; o código vai por outro comando, `vpnconnect otp <código>`, porque a CLI nunca pergunta no terminal e um agente não teria como responder a um prompt.
- **Desafios em sequência, com teto.** O Engine responde a cada `authn_status (continue)` do login por senha com o que o usuário mandar, até 3 desafios. O login pelo IdP continua com um passo só.

## Considered Options

- **`--otp` antecipado, como no Fortinet**: não serve, o código é enviado ao e-mail só depois da senha.
- **Prompt no terminal da CLI**: quebra o contrato da CLI (nunca pergunta) e o uso por agentes.
- **Cliente oficial da Check Point**: funciona, mas é proprietário e tiraria esse gateway do app.

## Consequences

- O Helper ganha o estado `waiting-otp` e o comando `otp` no protocolo v2, sem mudar o envelope; o cliente antigo ignora o estado desconhecido.
- A suíte do Helper cobre o login por senha diante do gateway falso: OTP certo e errado, senha errada, OTP inválido, cancelamento, prazo e escolha da opção de login.
- O formato exato do desafio por e-mail (o texto do `prompt`, se vem um passo só) é inferido dos clientes de referência e do manual do gateway; o aceite manual no gateway da PMDF confirma ou corrige `docs/checkpoint-protocol.md`.
