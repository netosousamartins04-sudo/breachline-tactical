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

Inclui uma campanha com três operações jogáveis — central de comunicações, depósito ferroviário e residencial — e progresso/recordes salvos no dispositivo. Cada operação tem layout, posicionamento de ameaças, civis e evidência próprios. Também há movimento em primeira pessoa, corrida, agachamento, mira de precisão, lanterna, carabina e pistola com munição separada, dois dispositivos de atordoamento não letais, áudio original, navegação de IA por grade, patrulha/investigação/combate, resgate e algemamento, pontuação por precisão/uso proporcional da força e reinício.

Controles no computador: **WASD** mover, **Shift** correr, **C** agachar, mouse mirar, botão direito mirar com precisão, clique disparar, **1/2** trocar carabina/pistola, **R** recarregar, **F** lanterna, **G** dispositivo de atordoamento, **Q** ordenar rendição, **E** interagir/algemar/coletar evidência e **Esc** pausar. Para uma rendição, desgaste a ameaça com cuidado e aponte para ela para dar o comando; aproxime-se e interaja para algemar. Proteja os civis e colete a evidência para concluir a missão.
