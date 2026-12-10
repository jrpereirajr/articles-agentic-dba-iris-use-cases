# Web Gateway

Este diretório contém a configuração do InterSystems Web Gateway.

O container `webgateway` usa a imagem oficial
`containers.intersystems.com/intersystems/webgateway:latest-em`, expõe a porta
web (host `52792` → container `80`) e se conecta ao IRIS via **superserver**
(`iris:1972`). A porta `1972` existe tanto na imagem Community quanto na
Enterprise (a Enterprise não tem servidor web embutido).

A configuração é feita por dois arquivos montados no container e indicados ao
entrypoint pelas variáveis `ISC_CSP_INI_FILE` e `ISC_CSP_CONF_FILE` no
`docker-compose.yml`:

- `CSP.ini` — define o servidor IRIS (`Ip_Address=iris`, `TCP_Port=1972`,
  credenciais `CSPSystem`/`SYS`) e, **principalmente**, mapeia os caminhos de
  aplicação (`[APP_PATH:/]`, `[APP_PATH:/csp]`, `[APP_PATH:/api]`) para o
  servidor `IRIS`. Sem esse mapeamento o merge com o `CSP.ini` padrão mantém
  `Default_Server=LOCAL` (`127.0.0.1:1972` dentro do gateway, inexistente), o
  que faz as requisições travarem.
- `CSP.conf` — configura o Apache do gateway: `csp-handler-sa` para
  `/csp/bin/Systems/` e `/csp/bin/RunTime/` (health check e admin) e
  `CSP On` para todas as demais rotas (`/csp/sys/`, `/api/atelier/`).

O Web Gateway não usa `nginx.conf`. Ele substitui o `nginx:alpine` genérico que
esperava a porta web `52773` dentro do container IRIS — porta que não existe em
imagens Enterprise (`latest-em`).

Para conferir o estado: `curl -u _SYSTEM:SYS http://localhost:52792/api/atelier/v1/`.
