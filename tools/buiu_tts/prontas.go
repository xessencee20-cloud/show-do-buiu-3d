package main

// Conexões já abertas com o serviço de voz. Abrir uma do zero custa várias idas e voltas
// pela internet; com uma à espera, a voz começa a chegar quase na hora.

import "time"

type pronta struct {
	ws   *wsClient
	hora time.Time
}

const validadeConexao = 20 * time.Second

var (
	prontas  = make(chan pronta, 3)
	repor    = make(chan struct{}, 1)
	abrirWSS = dialEdgeWSS
)

func conexaoPronta() *wsClient {
	defer pedirReposicao()
	for {
		select {
		case p := <-prontas:
			if time.Since(p.hora) < validadeConexao {
				return p.ws
			}
			p.ws.close()
		default:
			return nil
		}
	}
}

func pedirReposicao() {
	select {
	case repor <- struct{}{}:
	default:
	}
}

// manterConexoes repõe as conexões usadas. Só trabalha quando há fala acontecendo.
func manterConexoes() {
	for range repor {
		for len(prontas) < cap(prontas) {
			ws, _, err := abrirWSS(0)
			if err != nil {
				time.Sleep(2 * time.Second)
				break
			}
			prontas <- pronta{ws, time.Now()}
		}
	}
}
