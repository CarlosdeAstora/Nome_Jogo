# som_efeito.gd
# Toca um efeito sonoro de um disparo num ponto 3D, sorteando entre variações e variando um pouco o
# tom (AudioStreamRandomizer), e se apaga ao terminar. Uso:
#   SomEfeito.tocar(no_qualquer, posicao, SomEfeito.sorteio(lista_de_streams), volume_db)
class_name SomEfeito
extends AudioStreamPlayer3D

static var _sorteios: Dictionary = {}


## Um AudioStreamRandomizer por lista (criado uma vez): sorteia sem repetir a anterior e varia o tom.
static func sorteio(sons: Array, variacao_tom: float = 1.06) -> AudioStreamRandomizer:
	var chave := hash(sons)
	if _sorteios.has(chave):
		return _sorteios[chave]
	var r := AudioStreamRandomizer.new()
	r.playback_mode = AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS
	r.random_pitch = variacao_tom
	for s in sons:
		r.add_stream(-1, s)
	_sorteios[chave] = r
	return r


static func tocar(referencia: Node, posicao: Vector3, stream: AudioStream, volume_db: float = 0.0) -> SomEfeito:
	var som := SomEfeito.new()
	som.stream = stream
	som.volume_db = volume_db
	som.unit_size = 4.0          # audível bem até uns 4 m sem atenuar muito
	som.max_distance = 40.0
	som.attenuation_filter_cutoff_hz = 20500.0   # sem abafar com a distância (sons curtos e agudos)
	var raiz := referencia.get_tree().current_scene if referencia.get_tree().current_scene else referencia.get_tree().root
	raiz.add_child(som)
	som.global_position = posicao
	som.finished.connect(som.queue_free)
	som.play()
	return som
