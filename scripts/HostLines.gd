class_name HostLines
extends RefCounted
## Roteiro do apresentador. Marcas entre chaves mudam a interpretação e não aparecem na legenda:
##   {hype} {grito} {suspense} {sussurro} {lento} {ironia} {vitoria} {erro}  = tom daqui em diante
##   {600} = pausa de 600 milissegundos
## %s (ou {nome}) é preenchido por quem chama.

const ABERTURA := [
	"{grito}Boa noite, Brasil! {350}{abertura}Tá no ar o Show do Buiu! {300}{hype}Sete amigos, um cofre aberto e um milhão de reais em cima da mesa! {450}{ironia}Amizade é amizade... {350}dinheiro é outra conversa!",
	"{grito}Alô, alô, auditório! {350}{abertura}Chegou a hora do Show do Buiu! {400}{suspense}Hoje alguém sai daqui milionário... {500}{ironia}e alguém sai devendo a gasolina de volta!",
	"{abertura}Luzes acesas, coração acelerado, câmera ligada! {300}{grito}Começa agora o Show do Buiu! {400}{hype}Quem sabe, sobe. {250}Quem chuta... {400}{ironia}a gente se vê nos bastidores!",
]

const ACERTO := [
	"{suspense}A sua resposta está... {900}{vitoria}CERTA!",
	"{sussurro}Olha... {700}{suspense}eu vou te contar uma coisa... {800}{vitoria}ACERTOU!",
	"{suspense}Eu não queria te falar isso... {850}{ironia}mas vou ter que pagar! {250}{vitoria}Certa resposta!",
	"{vitoria}É isso aí! {250}{acerto}Certa resposta, sem choro e sem vela!",
	"{suspense}E a resposta é... {900}{vitoria}CERTÍSSIMA! {250}{acerto}Pode bater palma, auditório!",
	"{ironia}Você estudou pra isso, foi? {500}{vitoria}Certa resposta!",
	"{suspense}Silêncio no estúdio... {900}{vitoria}TÁ CERTO!",
	"{acerto}Respondeu com a boca cheia! {250}{vitoria}Certa resposta!",
]

const ERRO := [
	"{suspense}A sua resposta está... {1100}{erro}errada.",
	"{sussurro}Ai, ai, ai... {700}{erro}Não foi dessa vez.",
	"{suspense}Eu torci por você... {800}{erro}mas a resposta está errada.",
	"{lento}Que pena... {600}{erro}Que pena mesmo. Passou pertinho.",
	"{suspense}Olha pra mim... {900}{erro}Não era essa.",
	"{ironia}Tava indo tão bem... {600}{erro}mas escorregou bem na frente do auditório todo!",
]

const CERTEZA := [
	"{grito}Paaara tudo! {500}{suspense}Letra %s, %s. {600}{sussurro}Posso perguntar? {400}{suspense}Você tem certeza?",
	"{suspense}Calma, calma, calma... {500}Você falou letra %s, %s. {600}{sussurro}Está certo disso?",
	"{lento}Letra %s... {400}%s. {700}{ironia}Essa carinha aí é de certeza ou é de fé?",
	"{suspense}Respira fundo. {500}Letra %s, %s. {600}{lento}É a sua resposta final?",
	"{suspense}Eu vou perguntar uma vez só. {600}Letra %s, %s... {500}{sussurro}posso confirmar?",
]

const PAROU := [
	"{acerto}Parou! {300}{ironia}Conta bancária agradece! {300}{acerto}%s leva %s para o cofre!",
	"{lento}Saber a hora de parar também é sabedoria... {500}{acerto}%s garantiu %s!",
	"{ironia}Foi medo ou foi juízo? {600}{acerto}Tanto faz, porque %s guardou %s!",
]

const CHAMADA := [
	"{hype}Levanta dessa cadeira, %s! {300}{grito}É a sua vez! {300}{hype}Vem pro centro do palco!",
	"{suspense}A próxima vítima é... {900}{grito}%s! {300}{hype}Pode vir, que a cadeira tá quente!",
	"{hype}Quero ver barulho nesse auditório! {250}{grito}Vem aí, %s!",
	"{ironia}Tem gente se escondendo atrás da cadeira... {500}{grito}Eu tô te vendo, %s! {300}{hype}Vem jogar!",
]

const CHAMADA_MOTOR := [
	"{hype}Abre caminho, auditório! {300}{grito}Acelera essa máquina, %s! {300}{hype}A cadeira quente é sua!",
	"{suspense}Ouviu o motor? {600}{grito}Vem aí, %s! {300}{hype}Pode acelerar até o centro do palco!",
]

const VALENDO := {
	"Fácil": [
		"{hype}Valendo %s, %s!",
		"{hype}Essa é pra aquecer. {200}Valendo %s, %s!",
		"{ironia}Essa até a minha avó sabe. {300}{hype}Valendo %s, %s!",
	],
	"Média": [
		"{hype}Agora o jogo ficou sério. {250}Valendo %s, %s!",
		"{hype}Valendo %s, %s! {250}{suspense}Presta atenção.",
		"{suspense}Acabou a moleza. {350}{hype}Valendo %s, %s!",
	],
	"Difícil": [
		"{suspense}Agora é pra gente grande. {450}{hype}Valendo %s, %s!",
		"{suspense}Ouviu esse silêncio? {600}É o auditório prendendo a respiração. {350}{tension}Valendo %s, %s.",
		"{tension}Valendo %s, %s. {450}{sussurro}Muita gente já parou aqui...",
	],
	"Milhão": [
		"{sussurro}Chegou a hora. {900}{suspense}Sem ajuda. {400}Sem pulo. {400}Sem ninguém. {700}{grito}Valendo %s, %s!",
	],
}

const RODADAS := [
	"",
	"{hype}Acabou a primeira rodada! {350}{suspense}Agora as perguntas ficam mais difíceis... {400}{grito}e o dinheiro começa a pesar!",
	"{suspense}Terceira rodada. {600}{lento}Cem mil, duzentos mil, trezentos mil... {500}{ironia}já pensou no que vai fazer com esse dinheiro? {450}{hype}Então segura, porque agora é difícil!",
	"{sussurro}Apaga a luz... {900}{suspense}%s está a uma pergunta do milhão. {700}{lento}Pode parar agora com quinhentos mil... {600}{suspense}ou arriscar tudo. {700}{grito}É a pergunta do milhão!",
]

const PLACAS := [
	"{hype}Auditório, é com vocês! {300}{grito}Levantem as placas!",
	"{hype}Plateia do meu Brasil! {300}{suspense}Vocês sabem essa? {400}{grito}Placas para o alto!",
]

const PULO := [
	"{ironia}Fugiu, hein? {350}{hype}Pulou a pergunta! %s",
	"{hype}Pula essa, produção! {250}%s",
]

const REVELAR := [
	"{suspense}Resposta confirmada. {700}{sussurro}Agora não tem mais volta...",
	"{suspense}Então tá confirmado. {700}{sussurro}Silêncio, por favor...",
	"{lento}Está feito. {700}{suspense}Será que %s acertou?",
]

static var _sacos: Dictionary = {}
static var _re: RegEx


## Sorteia sem repetir até gastar todas as opções.
static func sortear(nome: String, lista: Array) -> String:
	var saco: Array = _sacos.get(nome, [])
	if saco.is_empty():
		saco = range(lista.size())
		saco.shuffle()
		# não emenda a mesma fala de um saco no outro
		if lista.size() > 1 and int(saco.back()) == int(_sacos.get(nome + "#ult", -1)):
			saco.reverse()
	var i: int = saco.pop_back()
	_sacos[nome] = saco
	_sacos[nome + "#ult"] = i
	return str(lista[i])


static func legenda(texto: String) -> String:
	if _re == null:
		_re = RegEx.create_from_string("\\{([a-z]+|\\d{1,4})\\}")
	var s := _re.sub(texto, " ", true)
	while s.contains("  "):
		s = s.replace("  ", " ")
	return s.strip_edges()
