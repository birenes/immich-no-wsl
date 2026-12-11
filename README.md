# immich no WSL: o google fotos rodando no computador que você já usa

este é o jeito que eu uso pra guardar as minhas fotos em casa com o
[immich](https://immich.app), num notebook com windows que eu uso pra tudo,
inclusive pra jogar. sem docker desktop, sem abrir porta no roteador e sem
pagar nuvem.

se você prefere o caminho oficial, ele está aqui:
https://docs.immich.app/install/docker-compose/

> **aviso honesto:** a documentação do immich recomenda linux e desaconselha
> windows. este guia funciona porque o immich roda num linux de verdade
> dentro do windows (o WSL), mas suporte oficial pra problemas no windows é
> limitado. se você tem um computador sobrando, instalar ubuntu direto nele é
> o caminho mais simples.

---

## as três decisões que fazem isso funcionar bem

1. **docker dentro do WSL, sem docker desktop.** o immich roda num linux que
   já vem no windows. fica mais leve e, se você tem placa NVIDIA, a parte de
   inteligência artificial usa a placa direto.

2. **fotos e banco de dados dentro do linux, nunca numa pasta do windows.**
   quando o linux mexe num arquivo que está no lado windows (qualquer caminho
   que começa com `/mnt/c`, `/mnt/d`...), ele passa por uma ponte chamada 9P,
   que é bem mais lenta. com milhares de fotos, isso deixa o upload e a
   geração de miniaturas muito mais demorados. e o banco de dados nem
   funciona direito numa pasta do windows.

3. **tailscale pra acessar de qualquer lugar.** ele cria uma rede privada
   entre o computador e o celular. você vê e faz backup das fotos fora de
   casa sem abrir nada no roteador e sem deixar o immich exposto na internet.
   de quebra, resolve o acesso dentro de casa também, porque o WSL normalmente
   não aparece na rede local.

---

## o que você precisa

- windows 11, ou windows 10 22H2 (que já saiu do suporte da microsoft em
  outubro de 2025)
- **virtualização ligada na BIOS** (intel VT-x ou AMD-V). na maioria dos
  computadores já vem ligada. sem ela o WSL não abre.
- **16 GB de memória** no computador. o immich pede no mínimo 6 GB e
  recomenda 8 GB, e o resto fica pro windows.
- processador de 4 núcleos (2 é o mínimo). desde o immich v3, a parte de
  inteligência artificial exige um processador de 2012 pra cá (nível
  x86-64-v2). computador mais velho que isso pode não rodar.
- **espaço livre** do tamanho das suas fotos, mais uns 20% pras miniaturas e
  vídeos convertidos, mais folga. disco cheio é o maior risco deste setup
  (veja "cuidados")
- um celular com o app do immich (android ou iphone)

o computador precisa estar ligado pro celular mandar as fotos. se ele
estiver desligado, as fotos esperam no celular e sobem depois.

---

## passo a passo

### 1. instalar o WSL com ubuntu

no PowerShell como administrador:

```powershell
wsl --install -d Ubuntu-24.04
```

reinicie se ele pedir, abra o ubuntu pelo menu iniciar e crie seu usuário e
senha do linux.

### 2. levar o linux pro HD com espaço

o disco do linux é um arquivo (`ext4.vhdx`) que vai crescendo conforme as
fotos entram. por padrão ele fica no C:. se as fotos vão ficar em outro HD,
mova o linux pra lá antes de instalar qualquer coisa. no PowerShell:

```powershell
wsl --update
wsl --shutdown
wsl --manage Ubuntu-24.04 --move D:\WSL\Ubuntu
```

o `wsl --shutdown` desliga todos os linux que você tiver aberto. troque
`D:\WSL\Ubuntu` pelo HD que você escolheu.

esse arquivo só cresce: apagar fotos dentro do immich não devolve espaço pro
windows. existe a opção `--set-sparse`, que faria isso, mas a microsoft só deixa
ligar com o `--allow-unsafe` (o nome já diz). pra foto que você não pode
perder, não use.

### 3. dar memória ao WSL

crie (ou edite) o arquivo `C:\Users\SEU_USUARIO\.wslconfig`. tem um modelo em
[`wslconfig.exemplo`](wslconfig.exemplo):

```ini
[wsl2]
memory=8GB
swap=8GB
```

depois rode `wsl --shutdown` pra valer. com menos de 6 GB, o immich pode
travar quando você sobe muitos vídeos de uma vez.

### 4. ligar o systemd

no ubuntu, confira se o arquivo `/etc/wsl.conf` tem isto (nas versões novas
do ubuntu ele já vem assim):

```ini
[boot]
systemd=true
```

se precisou mudar, rode `wsl --shutdown` no PowerShell e abra o ubuntu de novo.

### 5. instalar o docker engine (dentro do ubuntu)

estes são os comandos da [documentação oficial do docker](https://docs.docker.com/engine/install/ubuntu/):

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker $USER
```

feche e abra o ubuntu de novo e teste com `docker run hello-world`.

### 6. baixar o immich

tudo dentro da sua pasta de usuário do linux, **nunca em `/mnt/...`**:

```bash
mkdir ~/immich-app
cd ~/immich-app
wget -O docker-compose.yml https://github.com/immich-app/immich/releases/latest/download/docker-compose.yml
wget -O .env https://github.com/immich-app/immich/releases/latest/download/example.env
```

### 7. configurar o `.env`

abra com `nano .env` e mude só isto:

```ini
# deixe assim: as duas pastas ficam dentro do Linux, ao lado deste arquivo
UPLOAD_LOCATION=./library
DB_DATA_LOCATION=./postgres

# tire o # do começo e use o seu fuso
TZ=America/Sao_Paulo
```

a senha do banco não se digita: este comando gera uma senha aleatória (só
letras e números, que é o que o immich aceita) e já grava no `.env`:

```bash
sed -i "s/^DB_PASSWORD=.*/DB_PASSWORD=$(tr -dc A-Za-z0-9 </dev/urandom | head -c 24)/" .env
```

faça isso **antes** do primeiro `docker compose up`. o banco guarda a senha na
hora em que é criado: depois disso, mudar o `.env` não muda a senha do banco e
o immich deixa de conectar.

o ponto que importa: `UPLOAD_LOCATION` e `DB_DATA_LOCATION` **não podem**
começar com `/mnt/`. se começarem, as fotos passam pela ponte lenta.

### 8. (opcional) usar a placa de vídeo NVIDIA

deixa a busca e o reconhecimento de rostos bem mais rápidos. você precisa do
driver NVIDIA atualizado no windows e do
[NVIDIA container toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html)
instalado no ubuntu (o driver tem que ser da versão 545 ou mais nova). depois
siga a parte de CUDA da
[documentação do immich](https://docs.immich.app/features/ml-hardware-acceleration/):

1. baixe o `hwaccel.ml.yml` na mesma pasta do `docker-compose.yml`.
2. no serviço `immich-machine-learning`, acrescente `-cuda` no fim da imagem
   (fica `...immich-machine-learning:${IMMICH_VERSION:-release}-cuda`).
3. no mesmo serviço, tire o `#` das linhas do `extends` e troque `cpu` por
   `cuda`.
4. suba de novo com `docker compose up -d`.

sem placa NVIDIA, pule este passo. funciona igual, só processa mais devagar.

### 9. ligar o immich

```bash
cd ~/immich-app
docker compose up -d
```

na primeira vez ele baixa tudo e leva alguns minutos. depois abra
`http://localhost:2283` no navegador do windows e crie a conta de
administrador.

### 10. tailscale (acesso de qualquer lugar)

crie uma conta em https://tailscale.com e, dentro do ubuntu:

```bash
curl -fsSL https://tailscale.com/install.sh | sh
sudo tailscale up
tailscale ip -4
```

o último comando mostra o endereço do seu computador na rede privada (começa
com `100.`). instale o app do tailscale no celular e entre com a mesma conta.

### 11. conectar o celular

no app do immich, use como endereço do servidor:

```
http://SEU_IP_DO_TAILSCALE:2283
```

entre com a sua conta, escolha os álbuns e ative o backup. esse endereço
funciona em casa e na rua.

### 12. fazer o immich ligar junto com o windows

o WSL não liga sozinho quando o windows inicia. o script
[`iniciar-com-windows.ps1`](iniciar-com-windows.ps1) cria uma tarefa que liga
o ubuntu quando você entra no windows e mantém ele ligado, sem janela aberta.
rode no PowerShell **como administrador**:

```powershell
powershell -ExecutionPolicy Bypass -File .\iniciar-com-windows.ps1
```

se o computador for notebook, desative a suspensão quando estiver na tomada.
suspenso, ele não recebe fotos.

---

## backup (o immich não é backup)

quem diz isso é a própria documentação do immich. ele guarda as fotos, mas se
esse HD morrer, vai tudo junto. a regra é 3-2-1: três cópias, em dois tipos
de armazenamento, uma delas fora de casa.

o que copiar, de dentro de `~/immich-app/library`:

| pasta | o que é | copiar? |
|---|---|---|
| `library/` `upload/` `profile/` | as fotos e vídeos originais | sim |
| `backups/` | cópia diária do banco (álbuns, rostos, organização) | **sim** |
| `thumbs/` `encoded-video/` | miniaturas e vídeos convertidos | não, o immich gera de novo |

e também o `.env` e o `docker-compose.yml`.

se for restaurar sem `thumbs/` e `encoded-video/`, crie as duas pastas dentro
da `UPLOAD_LOCATION`, vazias, com um arquivo escondido `.immich` em cada uma.
o immich confere essas pastas ao ligar e não sobe sem elas:

```bash
mkdir -p thumbs encoded-video && touch thumbs/.immich encoded-video/.immich
```

o passo a passo completo de restaurar (seção "restore from onboarding") está
na documentação oficial:
https://docs.immich.app/administration/backup-and-restore/

copiar só as fotos não basta: sem o banco, você recupera as fotos e perde os
álbuns e os rostos. o immich já faz a cópia do banco sozinho, todo dia às 2h,
e guarda as últimas 14 em `backups/`.

o script [`backup.sh`](backup.sh) faz essa cópia pra um HD externo. aqui a
ponte lenta não atrapalha, porque é uma cópia de vez em quando, não o uso do
dia a dia.

---

## ver as fotos pelo windows

no explorer, digite:

```
\\wsl$\Ubuntu-24.04\home\SEU_USUARIO_LINUX\immich-app\library
```

só olhe. não apague, mova nem edite nada por ali: o immich guarda o caminho de
cada arquivo no banco e não vai saber o que você mexeu. a própria
documentação dele diz pra não mexer nessa pasta.

---

## atualizar

```bash
cd ~/immich-app
docker compose pull
docker compose up -d
```

antes de atualizar:

1. leia as notas da versão em https://github.com/immich-app/immich/releases.
   de vez em quando uma versão pede um passo a mais, principalmente quando
   muda o primeiro número (do v2 pro v3, por exemplo).
2. faça o backup da seção acima, com a cópia do banco.
3. atualize o app do celular antes do servidor: o app costuma funcionar com a
   versão atual e a anterior, mas o servidor só com a mesma versão principal.
4. se a versão principal mudou, baixe o `docker-compose.yml` novo (o comando
   do passo 6, salvando com outro nome) e compare com o seu.

o immich não suporta voltar pra uma versão anterior. por isso o backup vem
antes.

---

## cuidados

- **disco cheio é o maior risco.** o disco do linux cresce dentro do HD do
  windows. se o HD encher e o linux precisar crescer, a distro inteira pode
  corromper, inclusive o banco do immich. deixe sempre uma boa folga livre.
- **memória.** se o immich travar quando você sobe vídeos, aumente o
  `memory` do `.wslconfig`.
- **nunca publique o seu `.env`.** ele tem a senha do banco.
- **não abra a porta 2283 no roteador** e não use o tailscale funnel. o immich
  foi feito pra ficar só na sua rede privada.
- **quem está na sua rede do tailscale alcança o immich.** se você divide a
  sua tailnet com outras pessoas, o aparelho de qualquer uma delas chega na
  porta 2283, e só a senha do immich separa elas das suas fotos. use uma senha
  forte e, pra trancar de verdade, restrinja o acesso nas regras (ACL) do
  tailscale.

---

## se você já instalou com as fotos numa pasta do windows

foi o meu caso no começo. pra trazer as fotos pra dentro do linux:

1. confira se o HD tem espaço livre pra caber a pasta de novo (o disco do
   linux mora no mesmo HD).
2. faça um backup antes.
3. desligue o immich (`docker compose down`, sem o `-v`), copie a pasta de
   `UPLOAD_LOCATION` inteira pra `~/immich-app/library` (inclusive os
   arquivos escondidos `.immich`, que o immich confere ao ligar), aponte o
   `.env` pra `./library` e ligue de novo (`docker compose up -d`):

   ```bash
   rsync -a --info=progress2 /mnt/d/CAMINHO/DA/SUA/PASTA/ ~/immich-app/library/
   ```

4. confira no app e no navegador se as fotos abrem normalmente. só depois
   disso decida o que fazer com a pasta antiga no windows. não apague antes.

---

## fontes

- requisitos do immich: https://docs.immich.app/install/requirements/
- instalação oficial: https://docs.immich.app/install/docker-compose/
- backup e restauração: https://docs.immich.app/administration/backup-and-restore/
- verificações de integridade: https://docs.immich.app/administration/system-integrity/
- atualizar: https://docs.immich.app/install/upgrading/
- aceleração por placa de vídeo: https://docs.immich.app/features/ml-hardware-acceleration/
- docker engine no ubuntu: https://docs.docker.com/engine/install/ubuntu/
- comandos do WSL: https://learn.microsoft.com/windows/wsl/basic-commands
- configuração do WSL: https://learn.microsoft.com/windows/wsl/wsl-config
