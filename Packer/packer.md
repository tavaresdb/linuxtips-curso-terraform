# Packer
O Packer é uma ferramenta da HashiCorp que automatiza a criação de imagens idênticas ou equivalentes para uma ou mais plataformas a partir de templates declarativos.

## Blocos principais
| Bloco          | Função 
|----------------|-------------------------------------------------------------|
| packer         | Determina requisitos do Packer e plugins                    |
| variable       | Declara entradas configuráveis                              |
| locals         | Calcula e reutiliza valores internos                        |
| source         | Configura um builder e a origem do artefato                 |
| build          | Seleciona sources e coordena provisioners e post-processors |
| provisioner    | Executa configuração na máquina temporária                  |
| post-processor | Processa o artefato depois da construção                    |

### Builder
É o componente do plugin responsável por criar um tipo de artefato. O plugin Amazon ofere, entre outros, o builder `amazon-ebs`, que produz AMIs baseadas em volumes EBS.

### Bloco source
Configura uma instância de um builder.

### Bloco build
Seleciona um ou mais sources e associa provisioners e post-processors. Ele funciona como a orquestração da construção: determina quais builds executar e quais operações aplicar durante e depois deles.

## Comandos básicos
```sh
packer init .

packer validate .

packer build .
```

> Pra fins de troubleshooting, pode ser útil emitir o seguinte comando durante a construção da imagem: `PACKER_LOG=1 PACKER_LOG_PATH=packer.log packer build .`.

## Packer com Ansible Roles e Ansible Galaxy
No exemplo prático, as tarefas foram escritas diretamente no playbook. Aqui, vamos abordar como encapsular essa lógica, declarando a dependência em um arquivo `requirements.yaml`, e deixar o Packer instalar a role automaticamente antes de executar o playbook.

### Ansible Role
Uma role é a forma que o Ansible usa para organizar automações em unidades reutilizáveis. Ela agrupa tarefas, variáveis, arquivos, templates, handlers e metadados relacionados a uma mesma responsabilidade.

O Ansible reconhece uma estrutura padronizada de diretórios, conforme exemplo abaixo:

```
roles/
└── nginx/
    ├── defaults/
    │   └── main.yml
    ├── files/
    ├── handlers/
    │   └── main.yml
    ├── meta/
    │   └── main.yml
    ├── tasks/
    │   └── main.yml
    ├── templates/
    ├── tests/
    └── vars/
        └── main.yml
```

> Não é obrigatório que uma role contenha todos esses diretórios. Devem existir apenas os componentes necessários para a sua finalidade.

#### tasks/main.yml
Contém a lista principal de tarefas executadas pela role.

```yaml
---
- name: Instalar o NGINX
  ansible.builtin.package:
    name: nginx
    state: present

- name: Garantir que o NGINX esteja habilitado
  ansible.builtin.service:
    name: nginx
    enabled: true
```

#### handlers/main.yml
Handlers são ações executadas quando uma tarefa informa que houve mudança e usa `notifiy`. O caso mais comum é reiniciar um serviço somente depois que seu arquivo de configuração for alterado.

É importante entender o contexto original do Ansible: ele foi criado para rodar repetidamente na mesma máquina ao longo do tempo. Você cria o servidor e dias depois roda o Ansible de novo para aplicar uma mudança de configuração. O handler garante que o serviço seja reiniciado apenas quando o arquivo de fato mudar.

Na construção de imagens com Packer, a instância é criada do zero a cada build, então handlers são menos críticos. Ainda assim, continuam úteis quando uma ação precisa acontecer condicionalmente, como validar uma configuração ou executar uma etapa final.

```yaml
# tasks/main.yml
- name: Publicar configuração do NGINX
  ansible.builtin.template:
    src: nginx.conf.j2
    dest: /etc/nginx/nginx.conf
    mode: "0644"
  notify: Reiniciar o NGINX

# handlers/main.yml
- name: Reiniciar o NGINX
  ansible.builtin.service:
    name: nginx
    state: restarted
```

> O comando usado em `notify` deve corresponder exatamente ao nome do handler.

#### files/
Armazena arquivos estáticos que serão copiados sem nenhum procedimento para a máquina provisionada - certificados, scripts, páginas html, arquivos de serviço, etc.:

```yaml
- name: Copiar página estática
  ansible.builtin.copy:
    src: index.html
    dest: /usr/share/nginx/html/index.html
    mode: "0644"
```

> O Ansible procura a página `index.html` no diretório `files/` da role automaticamente.

#### templates/
Contém templates processados pelo mecanismo Jinja2. Use quando o conteúdo do arquivo depende de variáveis.

```j2
# templates/site.conf.j2
server {
    listen {{ nginx_port }};
    server_name {{ nginx_server_name }};

    location / {
        root /usr/share/nginx/html;
        index index.html;
    }
}
````

```yaml
- name: Criar configuração do site
  ansible.builtin.template:
    src: site.conf.j2
    dest: /etc/nginx/conf.d/site.conf
    mode: "0644"
```

> A diferença entre os diretórios `files/` e `templates/` é que em `files/` o conteúdo é copiado sem renderização e em `templates/` o conteúdo é processado pelo Jinja2 e pode usar variáveis.

#### defaults/main.yml
Define valores padrão para as variáveis da role. Variáveis em `defaults` tem precedência baixa e são pensadas para opções que o consumidor deve conseguir sobrescrever.

```yaml
---
nginx_port: 80
nginx_server_name: _
nginx_debug_output: false
```

#### vars/main.yml
Também define variáveis, mas com precedência maior. Use para valores internos que não foram pensados como opções de personalização.

```yaml
---
nginx_package_name: nginx
```

> Regra prática: use `defaults` para interface configurável da role e `vars` com moderação para detalhes internos.

#### meta/main.yml
Contém metadados, dependências e informações usadas quando você quer publicar a role no Ansible Galaxy.

```yaml
---
galaxy_info:
  role_name: nginx
  author: equipe_plataforma
  description: Instala e configura o NGINX
  license: MIT
  min_ansible_version: "2.15"

dependencies: []
```

#### tests/
Pode reunir inventários e playbooks usados para testar a role localmente.

### Ansible Galaxy
O [Ansible Galaxy](https://galaxy.ansible.com/ui/) é o serviço oficial para descobrir e compartilhar conteúdo Ansible. É equivalente ao Terraform Registry para o ecossistema Ansible: você cria uma role e compartilha com a comunidade - sendo o Galaxy o local para isso.

Ao instalar o Ansible, o binário `ansible-galaxy` também é instalado, sendo este responsável por acessar o Galaxy e baixar as roles declaradas no arquivo de requisitos.

Pra fins de estudos, o foco será mantido sobre a role `nginxinc.nginx` (o nome identifica o namespace `nginxinc` e a role `nginx` no Galaxy) - mantida oficialmente pela nginx.

> Sempre que adotar uma role externa, acesse o reposório Git vinculado a ela no Galaxy. A documentação e os detalhes de configuração costuma ser mais completos nesses locais do que no próprio Galaxy.

#### Como avaliar uma dependência externa
A quantidade de downloads indica adoção, mas não garante qualidade ou segurança. Antes de incorporar uma role, verifique:

- quem é o mantenedor;
- repositório de origem e frequência de atualizações;
- versões do Ansible e sistemas operacionais suportados;
- documentação das variáveis disponíveis;
- licenciamento;
- issues e pull requests recentes;
- conteúdo das tarefas que executarão com privilégio elevado.

Uma role pode instalar pacotes, alterar repositórios e executar comandos como administrador. Trate-a como código de terceiros incorporado ao processo de construção da imagem.

#### Declarando dependências em `requirements.yml`
Ao invés de cada pessoa instalar manualmente a role, o projeto declara a dependência em um arquivo versionado junto ao código.

Exemplo de estrutura de pastas:

```
project/
├── ansible/
│   ├── playbook.yml
│   └── requirements.yml
└── aws-ubuntu.pkr.hcl
```

Conteúdo de `ansible/requirements.yml`:

```yaml
---
roles:
  - name: nginxinc.nginx
    version: "<VERSAO_EXATA_APROVADA>"
```

Pra fins de teste, a instalação poderia ser executada da seguinte forma - fora Packer:

```bash
ansible-galaxy role install -r ansible/requirements.yml
```

#### Utilizando a role no playbook
O playbook deixa de conter as tarefas de instalação diretamente e passa a declarar a role. Em vez de uma seção `tasks`, usamos uma seção `roles`:

```bash
---
- name: Preparar imagem com NGINX
  hosts: all
  become: true

  roles:
    - role: nginxinc.nginx
      vars:
        nginx_debug_output: true
```

Entendendo cada parte:

- `hosts: all`: aplica o play à máquina temporária fornecida pelo inventário do Packer;
- `become: true`: permite que as tarefas executem com elevação de privilégio;
- `roles`: lista as roles aplicadas ao host, no lugar de tasks;
- `role: nginxinc.nginx`: seleciona a role instalada pelo Galaxy;
- `vars`: passa parâmetros para essa utilização específica da role;
- `nginx_debug_output: true`: sobrescreve o valor padrão `false` definido em `defaults/main.yml` da role, fazendo com que, ao final da execução, ela imprima toda a configuração gerada para o NGINX.

Passar variáveis junto da declaração da role deixa explícito que esses valores pertencem àquela invocação. Se você tiver múltiplas roles no mesmo playbook, cada uma tem seu próprio contexto de variáveis, mesmo que os nomes coincidam.

Antes de configurar uma variável, consulte o arquivo `defaults/main.yml` da versão fixada da role no repositório Git. Nomes, tipos e comportamentos podem mudar entre versões.

#### Integrando o Galaxy ao Packer
O provisionador `ansible` do Packer aceita a opção `galaxy_file`. Ela aponta para o arquivo de requisitos que deve ser processado antes do playbook. Ao especificar essa opção, o Packer entende que precisará baixar o `ansible-galaxy` para baixar as dependências antes de rodar o playbook.

Exemplo:

```hcl
build {
  sources = ["source.amazon-ebs.ubuntu"]

  provisioner "ansible" {
    playbook_file = "./ansible/playbook.yml"
    galaxy_file   = "./ansible/requirements.yml"
    local_port    = 26000 // Opcional, podendo ser necessária a especificação em determinados cenários
  }
}
```

Com essa configuração, o fluxo completo funcionará da seguinte forma:

1. o Packer cria a instância temporária na AWS;
2. aguarda a conexão SSH;
3. prepara o inventário temporário do Ansible;
4. executa o `ansible-galaxy` usando `requirements.yml`;
5. instala a role `nginxinc.nginx`;
6. executa o playbook;
7. o playbook aplica a role contra a instância;
8. o Packer finaliza a instância e cria a AMI;
9. os recursos temporários são removidos.

Abaixo, outras opções relacionadas ao provisionador:

| Opção                | Finalidade 
|----------------------|--------------------------------------------------------|
| galaxy_file          | Aponta para o arquivo de requisitos do Galaxy          |
| galaxy_command       | Personaliza o comando usado para instalar dependências |
| galaxy_force_install | Personaliza o comando usado para instalar dependências |
| roles_path           | Informa caminhos de busca para roles                   |
| collections_path     | Informa caminhos de busca para collections             |

#### Roles próprias
O próprio time pode criar roles internas e mantê-las no próprio repositório, em um repositório Git ou dentro de uma collection interna. Para gerar a estrutura inicial de uma role, exexute o comando `ansible-galaxy role init my_role`.

Uma role local pode ser armazenada em:

```
ansible/
├── playbook.yml
└── roles/
    └── my_role/
        ├── defaults/
        ├── handlers/
        ├── meta/
        ├── tasks/
        ├── templates/
        └── vars/
```

E referenciada no playbook assim:

```yaml
---
- name: Aplicar configuração interna
  hosts: all
  become: true
  roles:
    - role: my_role
```

Uma role também pode ser instalada diretamente de um repositório Git, o que pode ser útil pra roles internas que não estão no Galaxy:

```yaml
---
roles:
  - name: intern_role
    src: https://github.com/org/ansible-intern-role.git
    scm: git
    version: "v1.2.3"
```