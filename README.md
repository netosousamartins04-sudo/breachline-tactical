# Breachline: Tactical

Um protótipo original de ação tática em 3D, feito em Godot 4 e pensado para Android. O projeto começa com uma missão curta em um cenário de treino, controles touch, disparo, recarga e oponentes com IA simples.

> Este é um projeto independente. Não usa código, mapas, personagens ou outros assets de *Ready or Not*.

## Jogar

- **Página do projeto:** https://netosousamartins04-sudo.github.io/breachline-tactical/
- **APK mais recente:** [Baixar para Android](https://github.com/netosousamartins04-sudo/breachline-tactical/releases/download/mobile-latest/Breachline.apk)

O APK é publicado automaticamente quando o workflow Android termina com sucesso. Se o link ainda não estiver disponível, confira a aba **Actions**.

Para ativar a página na primeira vez, abra **Settings → Pages → Build and deployment** e selecione **GitHub Actions** como origem. O workflow da página já está no repositório; a permissão desta sessão não permite alterar essa configuração.

## Executar no computador

1. Instale Godot 4.4.1 ou compatível.
2. Importe `project.godot` no Godot e execute a cena principal.
3. No computador, use **WASD** para mover, mouse para mirar, botão esquerdo para disparar e **R** para recarregar.

No Android, use os controles na tela; arraste o lado direito para mirar.

## Exportar para Android

Configure o Android SDK e os templates de exportação do Godot 4.4.1, abra o preset **Android** e exporte para `build/Breachline.apk`. O workflow `.github/workflows/android.yml` automatiza esse processo e publica o APK em Releases.

## Estado do protótipo

Inclui movimento em primeira pessoa, corrida, agachamento, lanterna, munição limitada e reserva, recarga, saúde, um edifício com várias salas e corredores, cobertura física, oito ameaças com patrulha e combate, três civis a proteger e condição de conclusão por zona segura.

Controles no computador: **WASD** mover, **Shift** correr, **C** agachar, mouse mirar, clique disparar, **R** recarregar e **F** lanterna.
