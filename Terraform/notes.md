# Requisitos
- Criar usuário no IAM com privilégio AdministratorAccess
  - Criar chave de acesso
- Criar bucket no S3

# Pós instalação
> [DOC](https://registry.terraform.io/providers/hashicorp/aws/latest/docs#authentication-and-configuration) utilizada como referência.

```bash
export AWS_ACCESS_KEY_ID="anaccesskey"
export AWS_SECRET_ACCESS_KEY="asecretkey"
export AWS_REGION="us-east-2"

terraform plan [-out "plan-name"] [-destroy]
terraform apply ["plan-name"]
```

> Acesse [esse](https://github.com/descomplicando-terraform/aula-oidc) tutorial para avaliar como utilizar o Terraform via OIDC - as variáveis aqui expostas permitirão fazer o bootstrap.

# Variáveis
> [DOC](https://developer.hashicorp.com/terraform/language/values/variables#assign-values-to-variables) utilizada como referência - atente-se, inclusive, a precedência e nome de arquivos mencionados na docmentação.

Exemplos de uso de variáveis no Terraform:

```bash
# Opção 1
terraform plan -var="instance_type=t3.medium"

# Opção 2
cat my-variables.tfvars
instance_type = "t3.medium"

terraform plan -var-file="my-variables.tfvars"

# Opção 3
export TF_VAR_instance_type="t3.medium"

terraform plan
```

# Estado
O bloco `removed` permitirá remover um recurso específico do estado sem alterar a infraestrutura subjacente - para maiores detalhes, consulte a [DOC](https://developer.hashicorp.com/terraform/language/block/removed):

```bash
vi main.tf
..

removed {
  from = aws_instance.example-2
  lifecycle {
    destroy = false
  }
}
```

> É importante remover a referência do recurso em outros trechos do código, de modo que ele não seja recriado.

O bloco `import` permitirá especificar a identidade do recurso existente e o endereço do recurso de destino para o qual deseja importar - para maiores detalhes, consulte a [DOC](https://developer.hashicorp.com/terraform/language/import/single-resource).

> Os provedores de nuvem usam métodos diferentes para identificar recursos, portanto, a identidade depende do seu provedor de nuvem e do tipo de recurso que você está importando.

```bash
vi main.tf
..

import {
  to = aws_instance.example-2
  id = "<RESOURCE-ID>"
}
```

> É importante adicionar a referência do recurso em outros trechos do código. Após conclusão do procedimento, o bloco `import` poderá ser removido.

Para importar recursos não gerenciados pelo Terraform em massa, consulte a [DOC](https://developer.hashicorp.com/terraform/language/import/bulk). Exemplo:

```bash
vi import.tfquery.hcl
..

list "aws_instance" "example-3" {
  provider = aws
  limit = 50
  config {
    region = "us-east-2"
    filter {
      name   = "tag:Name"
      values = ["import-bulk"]
    }
    filter {
        name = "instance-state-name"
        values = ["running"]
    }
  }
}

terraform query -generate-config-out=generated.tf
```

> Revise o conteúdo gerado, planeje a mudança (incluindo a movimentação das modificações para o arquivo principal) e aplique a mudança!

# Workspace
O comando `terraform workspace` permite criar diferentes espaços de trabalho para um mesmo projeto.

Na prática, cada workspace possui o seu próprio arquivo de estado, permitindo que o mesmo código gerencie infraestruturas diferentes. Isso significa que, ao trocar de workspace, o Terraform passa a utilizar outro estado, como se aquele projeto estivesse sendo executado pela primeira vez.

Principais características:
- Cada workspace tem seu próprio arquivo de estado.
- O código é compartilhado entre todos os workspaces.
- A troca de workspace é feita via CLI e não requer alteração nos arquivos de configuração.

> O foco aqui é na CLI, mas saiba que existe Workspaces do HCP Terraform (antigo Terraform Cloud/Enterprise), que são ambientes isolados na plataforma SaaS da HashiCorp, com permissões, variáveis e execuções próprias - ou seja, não têm relação direta com a CLI.

De todo modo, é importante considerar a seguinte ressalva mencionada na [docummentação oficial](https://developer.hashicorp.com/terraform/language/state/workspaces):

> Workspaces are not the recommended way to manage separate environments (e.g., staging vs. production). Instead, use separate configurations or modules.

Isso ocorre porque workspaces compartilham o mesmo código e backend, o que dificulta:
- O gerenciamento de credenciais e permissões diferentes por ambiente.
- A aplicação de políticas de segurança específicas.
- A revisão de mudanças antes de aplicar em produção.

Por esses motivos, atualmente existem estratégias mais recomendadas para gerenciar múltiplos ambientes de forma mais robusta, como:

- Diretórios separados por ambiente: cada ambiente tem seu próprio diretório com configurações específicas (backend, variáveis, etc.) e um módulo compartilhado.
  - Exemplo:
    ```
    environments/
    ├── dev/
    │   ├── main.tf
    │   └── terraform.tfvars
    ├── staging/
    │   ├── main.tf
    │   └── terraform.tfvars
    └── production/
        ├── main.tf
        └── terraform.tfvars
    ```
- Uso de módulos: centralize a lógica em módulos reutilizáveis e invoque-os com parâmetros diferentes para cada ambiente.
- Terragrunt: ferramenta que estende o Terraform com funcionalidades como DRY (Don't Repeat Yourself) e gerenciamento de múltiplos ambientes.
- Workspaces do HCP Terraform: ao utilizar a plataforma da HashiCorp, os workspaces nativos dela oferecem isolamento completo, permissões e variáveis por ambiente.

Então, em quais situações pode ser uma boa o uso de workspaces?
- Testes temporários: criar um workspace para testar uma alteração em ambiente isolado, sem afetar o estado principal.
- Feature branches: em fluxos de trabalho com branches, cada branch pode ter seu próprio workspace para validar mudanças.
- Ambientes de demonstração: para criar rapidamente uma demonstração da infraestrutura sem duplicar o código.
- Infraestruturas efêmeras: ambientes que são criados e destruídos com frequência, como pipelines de CI/CD.

## Comandos básicos do workspace
```bash
terraform workspace list

terraform workspace show

terraform workspace new [workspace-name]

terraform workspace select [workspace-name]

terraform workspace delete [workspace-name]
```

# Drift
É uma situação em que a infraestrutura real deixa de estar sincronizada com aquilo que o Terraform espera encontrar.

Em outras palavras, existe uma diferença entre:
- O código HCL (configuração declarada).
- O arquivo de estado (registro do que o Terraform gerenciou).
- A infraestrutura existente no provedor.

Essa inconsistência normalmente acontece quando um recurso é alterado fora do Terraform.

Ao executar um planejamento tradicional - `terraform plan` - o Terraform apenas informa que existe uma alteração necessária, porém ele não informa explicitamente que essa alteração aconteceu fora do Terraform. Ou seja, o plano apenas mostra qual mudança será realizada para que a infraestrutura volte ao estado declarado no código.

Para identificar explicitamente um Drift, o Terraform oferece o modo Refresh Only (somente atualização), podendo ser executado da seguinte forma: `terraform plan -refresh-only`.

O modo Refresh Only instrui o Terraform a criar um plano que atualiza o arquivo de estado para corresponder às alterações feitas em objetos remotos fora do Terraform.

Nesse caso, o Terraform não gera um plano para alterar a infraestrutura. O objetivo é apenas comparar o estado atual dos recursos com o arquivo de estado e, se aplicado, atualizar o estado sem modificar os recursos remotos.

## A importância de identificar o Drift
Saber apenas que existe uma modificação nem sempre é suficiente. É importante descobrir se:
- A alteração foi feita por outro membro da equipe.
- Alguém modificou o recurso manualmente.
- Outro projeto Terraform passou a gerenciar o mesmo recurso.
- Uma automação externa realizou alterações inesperadas.

Essa informação é fundamental para investigar possíveis problemas na infraestrutura e manter a consistência do ambiente.

# Módulos
> [DOC](https://developer.hashicorp.com/terraform/language/modules) utilizada como referência.

Um módulo no Terraform é um contêiner que agrupa um conjunto de recursos que são usados em conjunto. A documentação oficial define que todo conjunto de arquivos .tf em um diretório, por menor que seja, constitui um módulo. O diretório onde você executa os comandos terraform é o módulo raiz (root module). Os módulos chamados a partir dele são módulos filhos (child modules).

> A documentação oficial estabelece uma hierarquia clara:
> - Módulo raiz (root module): o diretório onde o Terraform é executado. Contém a configuração do backend, as chamadas aos módulos filhos e, opcionalmente, recursos próprios.
> - Módulo filho (child module): qualquer módulo referenciado por meio de um bloco module. Pode, por sua vez, chamar outros módulos, criando uma árvore de dependências.

O uso de módulos resolve o problema de replicação de código entre ambientes. Quando um projeto cresce e exige ambientes separados (desenvolvimento, homologação, produção), sem módulos seria necessário duplicar toda a definição de recursos em cada pasta. Com módulos, a lógica de infraestrutura é escrita uma única vez e referenciada em cada ambiente, que apenas fornece parâmetros específicos. Isso transforma o módulo em um verdadeiro produto de infraestrutura, encapsulando a maneira correta de provisionar aquele conjunto de recursos.

![](img/modules-overview.png)

Quando você executa `terraform init` em um diretório que contém blocos module:
1. O Terraform lê a configuração e identifica o argumento source de cada módulo.
2. Se a fonte for um caminho local, ele simplesmente referencia o diretório. Caso seja um repositório Git ou um módulo do Registry, o Terraform faz o download do código e o armazena em .terraform/modules.
3. Os providers exigidos pelo módulo (declarados em required_providers) são baixados e instalados.
4. Durante o plan e o apply, os recursos do módulo são incorporados ao grafo de dependências, como se tivessem sido declarados no próprio módulo raiz.

O Terraform não mantém cópia permanente dos módulos remotos no seu repositório de código-fonte. A pasta .terraform/modules é local e temporária, podendo ser recriada a qualquer momento com terraform init.

Um módulo não deve incluir:
- Backend: sempre definido apenas no módulo raiz.
- Valores específicos de ambiente: devem ser passados como inputs, nunca devem ser fixados dentro do módulo.
- Configurações de provider com valores absolutos, como por exemplo região fixa: o módulo deve ser genérico - no exemplo em questão, a região deve ser definida no root ou passada como variável.

## Boas práticas
- Mantenha o módulo raiz enxuto – apenas a configuração do backend, providers e chamadas a módulos.
- Use required_providers nos módulos – declare as dependências de provider explicitamente.
- Defina variáveis com default sempre que possível – facilite a vida do consumidor, exija apenas o essencial.
- Documente a interface do módulo – descreva as variáveis (com description) e os outputs. Considere gerar documentação com ferramentas como terraform-docs.
- Separe ambientes em pastas distintas – cada ambiente é um módulo raiz independente, com seu próprio backend.
- Não armazene o state em controle de versão – o state deve ficar em backends remotos seguros.
- Adote versionamento em módulos remotos – use tags de Git ou versões do Registry para controlar atualizações.
- Teste o módulo isoladamente – antes de promovê-lo à produção, valide seu comportamento em um ambiente de testes.
- Mantenha o módulo pequeno e focado – um módulo deve fazer uma coisa bem. Evite módulos monolíticos.
- Use outputs para expor informações relevantes – facilita a integração com outros módulos ou a extração de dados após o apply.

## Movendo recursos para módulos
Quando uma infraestrutura é inicialmente criada sem módulos (recursos soltos no módulo raiz) e posteriormente se deseja encapsulá-la em um módulo, o Terraform precisa entender que o objeto real na nuvem não é um recurso novo, mas sim o mesmo que já existia.

O bloco `moved` atua exclusivamente sobre o arquivo de estado. Ele instrui o Terraform a alterar o endereço (address) de um recurso no estado, refletindo uma nova organização de código, por exemplo, movendo aws_instance.example-1 para module.development.aws_instance.example-1. Nenhuma chamada à API do provedor é realizada por causa do moved em si, apenas o mapeamento interno é atualizado.

A documentação oficial recomenda o uso de blocos `moved` como a forma mais segura e rastreável de refatorar configurações, porque as alterações são exibidas no plan e aplicadas via apply normal, podendo ser revisadas junto com outras mudanças.

Para maiores informações, consulte:
- [Refactor modules](https://developer.hashicorp.com/terraform/language/modules/develop/refactoring).
- [terraform state mv command](https://developer.hashicorp.com/terraform/cli/commands/state/mv).

Importante:
- Garanta que o destino corresponda exatamente a um recurso declarado: O endereço `to` deve existir na configuração atual. Caso contrário, o Terraform emitirá um erro durante o plan.
- Evite mover o mesmo recurso várias vezes: Se um recurso já foi movido, remova o bloco `moved` antigo antes de adicionar um novo para o mesmo recurso.
- Use `terraform plan` para validar: Sempre revise o plano gerado. Ele deve mostrar apenas a movimentação (e eventuais mudanças de atributos desejadas). Se aparecer destroy e create, há algo errado no mapeamento ou na configuração de destino.
- Cuidado com ambientes ainda não migrados: Se você mantiver o bloco `moved` no código e outro ambiente (por exemplo, production) ainda não executou essa migração, o bloco tentará mover um recurso que não existe naquele state, gerando erro. Remova o bloco após a migração em todos os ambientes aplicáveis, ou utilize estruturas condicionais (como variáveis) para controlar sua presença.
- Módulos chamados com `count` ou `for_each`: Ao mover para instâncias específicas de um módulo que usa `count`, inclua o índice no endereço: `from = aws_instance.example[0]` e `to = module.dev[0].aws_instance.example`.
- Combine com `removed` se necessário: Se além de mover você também está removendo recursos da configuração, entenda a diferença: `moved` apenas realoca endereços; `removed` remove do state sem destruir. Em refatorações complexas, você pode usar ambos.
- Mantenha o mesmo backend: Durante a migração, é importante que o state esteja acessível e que o backend configurado seja o mesmo que gerenciava o recurso originalmente.

# Functions, locals e console no Terraform
Essas ferramentas são essenciais para transformar, validar e reutilizar valores sem depender exclusivamente de variáveis fornecidas pelo usuário.

Quando um módulo recebe inputs ou coleta informações via data sources, muitas vezes é necessário adaptá-los antes de usá-los como argumentos de recursos. As funções embutidas do Terraform oferecem mais de 100 transformações diferentes, e o locals permite armazenar resultados intermediários de forma organizada, melhorando a legibilidade e a manutenção do código.

Para maiores informações, consulte:
- [Built-in Functions](https://developer.hashicorp.com/terraform/language/functions).
- [Use locals](https://developer.hashicorp.com/terraform/language/values/locals).
- [terraform console command](https://developer.hashicorp.com/terraform/cli/commands/console).

## O papel das functions e do locals
As functions são a forma primária de transformar dados dentro da linguagem HCL. Elas permitem operações como:
- Converter strings para maiúsculas/minúsculas.
- Concatenar e fatiar textos.
- Trabalhar com coleções (listas, mapas, conjuntos).
- Realizar cálculos matemáticos.
- Codificar/decodificar formatos como JSON e YAML.
- Manipular endereços IP e blocos CIDR, entre muitas outras.

O bloco locals complementa as funções, oferecendo um local centralizado para definir expressões que serão reutilizadas em vários pontos do módulo. Embora se pareçam com variáveis, os locals não podem ser alterados pelo usuário do módulo. Eles funcionam como constantes ou expressões nomeadas, cujo valor é calculado internamente.

Exemplos:
```tf
locals {
  tag_name = lower(var.tag_name)
}

resource "aws_instance" "example-1" {
  # ...
  tags = {
   Name = local.tag_name
  }
}

// Pode ser referenciado em qualquer outro recurso que precise do nome padronizado
resource "aws_s3_bucket" "example-1" {
  bucket = local.tag_name
}
```

```tf
// Pode conter múltiplas expressões e inclusive referenciar outros locals
locals {
  region_short = "usw2"
  full_name    = "${local.region_short}-${lower(var.name)}"
}
```

Juntos, functions e locals ajudam a:
- Evitar repetição: uma expressão complexa é definida uma vez e referenciada por um nome amigável (local.nome).
- Simplificar a leitura: quem lê o código vê um nome significativo em vez de uma longa cadeia de funções aninhadas.
- Abstrair transformações: o consumidor do módulo fornece dados brutos; o módulo internamente os adapta conforme necessário.
- Facilitar a manutenção: alterações na lógica de transformação são feitas em um único lugar.

## O comando terraform console
O `terraform console` é uma ferramenta interativa que permite testar expressões e funções antes de inseri-las no código. Ele carrega o estado e a configuração do módulo atual (incluindo variáveis, data sources e recursos existentes), possibilitando experimentação com valores reais ou hipotéticos.

Para iniciá-lo, execute no diretório do módulo raiz:
```bash
terraform console
```

Dentro do console, você pode digitar expressões e receber o resultado imediatamente:
```bash
> lower("SERVIDOR")
"servidor"

> max(5, 12, 9)
12

> cidrsubnet("10.0.0.0/16", 8, 2)
"10.0.2.0/24"
```

> Sobre a função `cidrsubnet(prefix, newbits, netnum)`, a mesma funciona da seguinte forma:
> - prefix: bloco CIDR original (por exemplo, "10.0.0.0/16").
> - newbits: quantos bits adicionais usar para a sub-rede (por exemplo, se o prefixo é /16 e usamos newbits = 8, a sub-rede terá /24).
> - netnum: qual sub-rede específica criar (começando em 0); netnum = 0 retorna a primeira sub-rede, netnum = 1 a segunda sub-rede, e assim sucessivamente.

O console é extremamente útil para:
- Testar funções com diferentes entradas sem precisar executar um plan ou apply.
- Explorar atributos de recursos já provisionados.
- Validar rapidamente a sintaxe de expressões complexas.

> Strings literais no console precisam ser envolvidas em aspas, assim como em qualquer arquivo .tf.

## Boas práticas
- Use terraform console para experimentar – teste funções com valores reais ou fictícios antes de incluí-los no código.
- Centralize transformações em locals – evite espalhar a mesma chamada de função em vários lugares.
- Dê nomes significativos aos locals.
- Mantenha o locals próximo ao topo do arquivo – facilita a leitura e a compreensão das transformações que ocorrem no módulo.
- Não use locals para valores que realmente precisam ser variáveis. Se é uma derivação interna, use locals.
- Documente expressões complexas - ajuda muito quem for dar manutenção.
- Conheça as limitações das funções – nem toda operação está disponível como built-in. Para lógicas mais complexas, considere o uso de data sources ou providers especializados.
- Evite funções muito aninhadas – se uma expressão está ficando ilegível, quebre-a em múltiplos locals intermediários.

# Meta-argumentos
Os meta-argumentos são uma classe de argumentos integrados à linguagem de configuração do Terraform que controlam como o Terraform cria e gerencia sua infraestrutura.

O desenvolvedor do provedor determina os argumentos específicos do recurso, mas todos os recursos suportam meta-argumentos que permitem gerenciar o ciclo de vida da infraestrutura dos recursos, incluindo o comportamento de destruição, a prevenção da destruição e o estabelecimento de dependências entre recursos. Os meta-argumentos fornecidos pelo Terraform podem ser consultados na [documentação oficial](https://developer.hashicorp.com/terraform/language/meta-arguments).

# Condicionais
Uma expressão condicional usa o valor de uma expressão booleana para selecionar um entre dois valores. A sintaxe é: `condition ? true_val : false_val`. Se a condition for `true`, o resultado é `true_val`. Se for `false`, o resultado é `false_val`.

Exemplo básico - se a variável estiver vazia, usa um valor padrão:
```tf
var.env == "" ? "dev" : var.env
```

> Esse exemplo retorna "dev" se `var.env` for uma string vazia ou o próprio valor de `var.env` caso contrário.

Para maiores informações, consulte:
- [Conditional Expressions](https://developer.hashicorp.com/terraform/language/expressions/conditionals).

## O meta-argumento COUNT como condicional
O meta-argumento `count` é frequentemente utilizado para criação condicional de recursos.

Por padrão, cada bloco resource configura um objeto de infraestrutura. Com `count`, você pode criar múltiplas instâncias ou, usando uma condicional, criar zero ou uma instância.

Sintaxe:
```tf
count = var.cond ? 1 : 0
```

- Se `var.cond` for `true`, o recurso é criado (1 instância).
- Se `var.cond` for `false`, o recurso não é criado (0 instâncias).

Exemplo prático:
```tf
resource "aws_instance" "databases" {
  count = var.create_db ? 1 : 0

  ami           = data.aws_ami.amazon_linux.id
  instance_type = "t2.micro"
}
```

Quando `var.create_db` for `true`, a instância será criada. Quando for `false`, nenhuma instância será criada.

## Feature flags como condicional
Feature flags são uma aplicação prática de condicionais em módulos. Elas permitem ativar ou desativar funcionalidades no módulo sem alterar o código-fonte.

Exemplo:
```tf
variable "create_db" {
  type        = bool
  description = "Feature flag para criar banco de dados"
  default     = false
}
```

No recurso:
```tf
resource "aws_instance" "databases" {
  count = var.create_db ? 1 : 0
  # ...
}
```

Quando o usuário do módulo define `create_db = true`, o banco de dados é criado. Quando é `false` (ou omitido), ele não é criado.

A decisão sobre o valor padrão de uma feature flag é uma decisão de projeto:
- Default false: a funcionalidade só é ativada se o usuário explicitamente solicitar. Ideal para funcionalidades novas que podem quebrar compatibilidade.
- Default true: a funcionalidade é ativada por padrão e o usuário precisa desativá-la se não quiser. Ideal para funcionalidades de segurança ou correções obrigatórias.

## Operadores lógicos em condicionais
A documentação oficial do Terraform lista três operadores lógicos principais:

| Operador | Nome | Comportamento                                               |
|----------|------|-------------------------------------------------------------|
| &&       | AND  | `true` se ambos os lados forem `true`                       |
| \|\|     | OR	  | `true` se pelo menos um dos lados for `true`                |
| !	       | NOT  | Inverte o valor booleano (`true` vira `false` e vice-versa) |

Exemplo com AND (&&):
```tf
cond = var.create_db && var.env == "prd"
```

Neste caso, o banco de dados só será criado se ambas as condições forem verdadeiras:
- `var.create_db` for `true`.
- `var.env` for igual a "prd".

Exemplo com OR (||):
```tf
cond = var.env == "prd" || var.env == "staging"
```

O banco de dados será criado se o ambiente for produção OU staging.

> Atenção: Os operadores lógicos no Terraform não fazem short-circuit (curto-circuito). Isso significa que `var.foo` || `var.foo.bar` pode produzir um erro se `var.foo` for `null`, porque ambos os lados são avaliados.

Claro. Segue a transcrição de todo o conteúdo da imagem:

## Exemplo prático completo
Aqui podemos ver um exemplo completo de um módulo com feature flag e condição baseada em ambiente:

```tf
# Variáveis do módulo
variable "create_db" {
  type        = bool
  description = "Feature flag para criar banco de dados"
  default     = false
}

variable "env" {
  type        = string
  description = "Ambiente de implantação (dev, staging, producao)"
  default     = "dev"
}

# Recurso com condicional
resource "aws_instance" "databases" {
  count = var.create_db && var.env != "dev" ? 1 : 0
  ami   = data.aws_ami.amazon_linux.id
  instance_type = "t2.micro"

  tags = {
    Name = "db-${var.env}"
  }
}

# Uso no módulo root
module "infra" {
  source   = "git::https://github.com/org/modulo.git?ref=v1.1.0"
  create_db = true
  env = "prd"
}
```

Neste caso, o banco de dados será criado porque:
- `create_db` é true.
- `env` é diferente de dev.

# Blocos dinâmicos
Um dynamic block é um construtor especial que age como uma expressão `for`, mas produz blocos aninhados em vez de um valor tipado complexo. Ele itera sobre uma coleção (lista, set ou map) e gera um bloco para cada elemento.

> Diferente do `for_each`, que cria múltiplas instâncias de um recurso, o dynamic block gera múltiplos blocos internos dentro de um único recurso. Isso é especialmente útil para configurações como ebs_block_device, ingress (security groups), setting (Elastic Beanstalk), entre outros.

Para maiores informações, consulte:
- [dynamic Blocks](https://developer.hashicorp.com/terraform/language/expressions/dynamic-blocks).

## O problema dos blocos estáticos
Alguns recursos no Terraform permitem a definição de blocos aninhados repetíveis. Por exemplo, no recurso `aws_instance`, é possível adicionar múltiplos blocos `ebs_block_device` para anexar discos extras à instância.

Exemplo com blocos estáticos (hardcoded):
```tf
resource "aws_instance" "exemplo" {
  ami           = "ami-123"
  instance_type = "t2.micro"

  ebs_block_device {
    device_name = "/dev/sdb"
    volume_size = 50
  }

  ebs_block_device {
    device_name = "/dev/sdc"
    volume_size = 60
  }
}
```

Problemas dessa abordagem:
- O número de discos é fixo no código.
- Não é possível permitir que o usuário do módulo defina dinamicamente quantos discos quer.
- Qualquer alteração exige edição manual do código.

É exatamente para resolver esse tipo de problema que os blocos dinâmicos existem.

## Componentes do bloco dinâmico
| Componente             | Descrição                                                                                             |
|------------------------|-------------------------------------------------------------------------------------------------------|
| Label (`block_name`)   | Especifica qual tipo de bloco aninhado será gerado - por exemplo: "ebs_block_device"                  |
| `for_each`             | A coleção a ser iterada (pode ser um map, set ou list)                                               |
| `iterator` (opcional)  | Nome da variável temporária que representa o elemento atual. Se omitido, usa o label do dynamic block |
| `labels` (opcional)    | Lista de strings para especificar os labels dos blocos gerados                                        |
| `content`              | Define o corpo de cada bloco gerado. É aqui que você usa o iterador                                   |

## O objeto iterador
O iterador (`ebs_block_device`, no exemplo abaixo) tem dois atributos:

- key: a chave do map ou o índice da lista. Se for um set, key é idêntico a value.
- value: o valor do elemento atual.

```tf
dynamic "ebs_block_device" {
  for_each = var.extras_volumes

  content {
    device_name = ebs_block_device.value.device_name
    volume_size = ebs_block_device.value.volume_size
  }
}
```

## Bloco dinâmico com list e set
Podemos usar lists ou sets em vez de maps, mas lembre-se de que, nesses casos, o iterador terá apenas value e key será igual a value para sets.

Exemplo com lista:
```tf
variable "extras_volumes" {
  type = list(object({
    device_name = string
    volume_size = string
  }))
  default = []
}

resource "aws_instance" "example-1" {
  # ...

  dynamic "ebs_block_device" {
    for_each = var.extras_volumes

    content {
      device_name = ebs_block_device.value.device_name
      volume_size = ebs_block_device.value.volume_size
    }
  }
}
```

Uso:
```tf
extras_volumes = [
  { device_name = "/dev/sdb", volume_size = "50" },
  { device_name = "/dev/sdc", volume_size = "70" }
]
```

## Outros

### Blocos dinâmicos aninhados (multi-level)
Alguns recursos possuem múltiplos níveis de blocos aninhados. É possível aninhar dynamic blocks dentro de outros dynamic blocks.

Exemplo:
```tf
variable "load_balancer_origin_groups" {
  type = map(object({
    origins = set(object({
      hostname = string
    }))
  }))
}

resource "aws_lb" "exemplo" {
  # ...

  dynamic "origin_group" {
    for_each = var.load_balancer_origin_groups

    content {
      name = origin_group.key

      dynamic "origin" {
        for_each = origin_group.value.origins

        content {
          hostname = origin.value.hostname
        }
      }
    }
  }
}
```

> Ao usar dynamic blocks aninhados, vale prestar atenção aos símbolos dos iteradores: `origin_group.value` refere-se ao elemento do bloco externo, enquanto `origin.value` refere-se ao elemento do bloco interno.

### O que não pode ser gerado com blocos dinâmicos
Um dynamic block só pode gerar argumentos que pertencem ao tipo de recurso, data source, provider ou provisioner que está sendo configurado.

Não é possível gerar blocos de meta-argumentos, como:
- lifecycle
- provisioner
- connection

Isso ocorre porque o Terraform precisa processar esses meta-argumentos antes de avaliar expressões com segurança.

### Combinando blocos dinâmicos com blocos estáticos
Você pode misturar blocos dinâmicos com blocos estáticos (hardcoded) dentro do mesmo recurso. Isso permite ter discos fixos e discos adicionais configuráveis pelo usuário.

## Boas práticas
A documentação oficial recomenda cautela no uso de dynamic blocks:

- Use com moderação: o uso excessivo de dynamic blocks pode tornar a configuração difícil de ler e manter. Use-os apenas quando necessário para esconder detalhes e construir uma interface limpa para um módulo reutilizável.

- Prefira blocos literais: sempre que possível, escreva os blocos aninhados de forma literal. Se você está definindo a maioria ou todos os argumentos de um resource usando atributos diretamente de uma variável de entrada, talvez seu módulo não esteja criando uma abstração útil.

- Documente a variável: explique claramente a estrutura esperada no README.md do módulo, especialmente se estiver usando mapas de objetos.

- Use iterator para clareza: em blocos aninhados, use o argumento iterator para dar nomes diferentes aos iteradores e evitar confusão.

- Considere a função flatten: se você precisar gerar blocos a partir de estruturas de dados complexas, a função flatten pode ajudar a transformar a estrutura antes de iterar.

Use dynamic blocks quando:
- Você precisa permitir que o usuário do módulo defina quantos blocos serão gerados.
- O número de blocos é variável e não pode ser determinado em tempo de desenvolvimento.
- Você está construindo um módulo reutilizável que deve ser flexível.

Evite dynamic blocks quando:
- O número de blocos é fixo e pequeno.
- A configuração é simples e não precisa de abstração.
- O uso do dynamic block dificulta a leitura do código mais do que ajuda.

# Outros
Após publicar um módulo Terraform no GitHub, caso o repositório seja acessado via SSH, é necessário que a máquina tenha uma chave SSH autorizada no GitHub.

Caso ainda não exista uma chave, ela pode ser criada da seguinte forma:
```bash
ssh-keygen -b 3072 -t rsa -C "username@email.com" -f ~/.ssh/id_username_github
```

Adicione a chave privada ao `ssh-agent`:
```bash
ssh-add ~/.ssh/id_username_github
```

A chave pública (~/.ssh/id_username_github.pub) deve estar cadastrada na conta do GitHub.

Por fim, valide a autenticação:
```bash
ssh -T git@github.com
```

Em caso de sucesso, será exibida uma mensagem semelhante a: Hi xpto! You've successfully authenticated, but GitHub does not provide shell access.

# Referência
- TIPS: Treinamento Iac e Pipelines Specialist (LinuxTips)