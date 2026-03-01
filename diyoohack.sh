#!/bin/bash

# ============================================
# 🔥 DIYOO-HACK v4.2
# Ferramenta Profissional de Mods
# by diyoomods
# GitHub: https://github.com/diyoomods-cloud/DIYOO-HACK
# ============================================

# Cores profissionais
VERDE='\033[0;32m'
VERDE_CLARO='\033[1;32m'
AZUL='\033[0;34m'
AZUL_CLARO='\033[1;34m'
AMARELO='\033[1;33m'
VERMELHO='\033[0;31m'
VERMELHO_CLARO='\033[1;31m'
CIANO='\033[0;36m'
CIANO_CLARO='\033[1;36m'
ROXO='\033[0;35m'
BRANCO='\033[1;37m'
CINZA='\033[0;37m'
NC='\033[0m'

# ============================================
# VARIÁVEIS GLOBAIS
# ============================================
VERSAO="4.2"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG_DIR="$SCRIPT_DIR/logs"
BACKUP_DIR="$SCRIPT_DIR/backups"
OUTPUT_DIR="$SCRIPT_DIR/output"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
LOG_FILE="$LOG_DIR/execucao_$TIMESTAMP.log"

# Contadores por execução
TOTAL_MODIFICACOES=0
TOTAL_AVISOS=0
TOTAL_ERROS=0
INICIO=$(date +%s)

# Configurações padrão
BACKUP=true
ASSINAR=true
LIMPAR_CACHE=true
ADICIONAR_WATERMARK=false
BYPASS_LICENCA=false

# Palavras para modificação
PALAVRAS_PREMIUM=(
    "isPremium" "vip" "pro" "paid" "unlocked" "premium"
    "isVip" "subscription" "entitlement" "gold" "plus"
    "member" "hasSubscription" "isPro" "getVip" "unlock"
)

PALAVRAS_ADS=(
    "showAds" "canShowAds" "isAdsEnabled" "showBanner"
    "showInterstitial" "loadAd" "AdView" "AdManager"
    "AdMob" "FacebookAds" "mopub" "UnityAds" "AppLovin"
    "IronSource" "AdColony" "Chartboost" "Tapjoy"
)

PALAVRAS_ANALYTICS=(
    "Firebase" "GoogleAnalytics" "Mixpanel" "Amplitude"
    "Flurry" "Adjust" "Branch" "AppsFlyer"
)

PALAVRAS_LICENCA=(
    "LicenseChecker" "LVL" "GooglePlayLicensing" "PairIP"
    "verifyLicense" "checkLicense" "isLicensed" "LICENSED"
)

# Configuração da marca d'água
WATERMARK_TITULO="🔥 DIYOO-HACK"
WATERMARK_MENSAGEM="Visita o canal: @diyoomods"

# ============================================
# CRIAÇÃO DE DIRETÓRIOS
# ============================================
mkdir -p "$LOG_DIR" "$BACKUP_DIR" "$OUTPUT_DIR"

# ============================================
# FUNÇÃO: LOG
# ============================================
log() {
    local nivel="$1"
    local mensagem="$2"
    local timestamp=$(date +"%H:%M:%S")
    
    echo -e "$timestamp [$nivel] $mensagem" >> "$LOG_FILE"
    
    case $nivel in
        "INFO") echo -e "${AZUL}[INFO]${NC} $mensagem" ;;
        "SUCCESS") echo -e "${VERDE}[✓]${NC} $mensagem" ;;
        "WARN") echo -e "${AMARELO}[⚠]${NC} $mensagem"; TOTAL_AVISOS=$((TOTAL_AVISOS+1)) ;;
        "ERROR") echo -e "${VERMELHO}[✗]${NC} $mensagem"; TOTAL_ERROS=$((TOTAL_ERROS+1)) ;;
    esac
}

# ============================================
# FUNÇÃO: VALIDAR DEPENDÊNCIAS
# ============================================
validar_dependencias() {
    log "INFO" "A validar dependências..."
    local ok=true
    
    if ! command -v apktool &> /dev/null; then
        log "ERROR" "apktool não encontrado. Instala com: pkg install apktool"
        ok=false
    fi
    
    if ! command -v java &> /dev/null; then
        log "ERROR" "Java não encontrado. Instala com: pkg install openjdk-17"
        ok=false
    fi
    
    if ! command -v apksigner &> /dev/null; then
        log "WARN" "apksigner não encontrado. O APK não será assinado."
    fi
    
    $ok && log "SUCCESS" "Todas as dependências OK"
    return $ok
}

# ============================================
# FUNÇÃO: SELECIONAR APK
# ============================================
selecionar_apk() {
    local apks=()
    
    # Procurar APKs na pasta atual
    while IFS= read -r -d '' apk; do
        apks+=("$apk")
    done < <(find "$SCRIPT_DIR" -maxdepth 1 -name "*.apk" -o -name "*.apks" -print0 2>/dev/null)
    
    if [ ${#apks[@]} -eq 0 ]; then
        log "ERROR" "Nenhum APK encontrado na pasta atual"
        return 1
    fi
    
    echo ""
    log "INFO" "APKs disponíveis:"
    for i in "${!apks[@]}"; do
        echo "  $((i+1))) ${apks[$i]##*/}"
    done
    echo ""
    
    while true; do
        echo -n "👉 Escolhe o número do APK: "
        read escolha
        
        if [[ "$escolha" =~ ^[0-9]+$ ]] && [ "$escolha" -ge 1 ] && [ "$escolha" -le "${#apks[@]}" ]; then
            SELECTED_APK="${apks[$((escolha-1))]}"
            log "SUCCESS" "APK selecionado: ${SELECTED_APK##*/}"
            return 0
        else
            log "ERROR" "Opção inválida"
        fi
    done
}

# ============================================
# FUNÇÃO: DETETAR PROTEÇÕES
# ============================================
detetar_protecoes() {
    local pasta="$1"
    local protecoes=()
    
    log "INFO" "A detetar proteções no APK..."
    
    if [ ! -d "$pasta/smali" ]; then
        log "WARN" "Pasta smali não encontrada"
        return
    fi
    
    if grep -r -q "PairIP\|pairip\|PairIp" "$pasta/smali" 2>/dev/null; then
        protecoes+=("PairIP")
        log "WARN" "⚠️ Proteção PairIP detetada!"
    fi
    
    if grep -r -q "LicenseChecker\|LVL\|GooglePlayLicensing" "$pasta/smali" 2>/dev/null; then
        protecoes+=("LVL")
        log "WARN" "⚠️ Proteção LVL detetada!"
    fi
    
    echo "${protecoes[@]}"
}

# ============================================
# FUNÇÃO: PROCESSAR PALAVRAS
# ============================================
processar_palavras() {
    local pasta_base="$1"
    local tipo="$2"
    local encontrados=0
    local todas_pastas=()
    
    # Suporte multi-dex
    for pasta in "$pasta_base/smali" "$pasta_base/smali_classes"*; do
        [ -d "$pasta" ] && todas_pastas+=("$pasta")
    done
    
    case $tipo in
        "premium") palavras=("${PALAVRAS_PREMIUM[@]}") ;;
        "ads") palavras=("${PALAVRAS_ADS[@]}") ;;
        "analytics") palavras=("${PALAVRAS_ANALYTICS[@]}") ;;
        *) return 0 ;;
    esac
    
    for pasta_smali in "${todas_pastas[@]}"; do
        for PALAVRA in "${palavras[@]}"; do
            mapfile -t ficheiros < <(grep -l -r "$PALAVRA" "$pasta_smali" --include="*.smali" 2>/dev/null)
            
            for F in "${ficheiros[@]}"; do
                log "SUCCESS" "Encontrado: ${F#$pasta_base/}"
                ((encontrados++))
                
                case $tipo in
                    "premium")
                        sed -i 's/iget-boolean \(.*\), .*, .*;->'"$PALAVRA"':Z/const\/4 \1, 0x1/g' "$F"
                        sed -i 's/\(.*\)->'"$PALAVRA"':Z/const\/4 \1, 0x1/g' "$F"
                        sed -i 's/invoke-.*, .*;->is'"$PALAVRA"'()Z/const\/4 v0, 0x1/g' "$F"
                        ;;
                    "ads"|"analytics")
                        sed -i 's/iget-boolean \(.*\), .*, .*;->'"$PALAVRA"':Z/const\/4 \1, 0x0/g' "$F"
                        sed -i 's/\(.*\)->'"$PALAVRA"':Z/const\/4 \1, 0x0/g' "$F"
                        sed -i 's/invoke-.*, .*;->'"$PALAVRA"'.*/# removed by bot/g' "$F"
                        ;;
                esac
            done
        done
    done
    
    TOTAL_MODIFICACOES=$((TOTAL_MODIFICACOES + encontrados))
    return $encontrados
}

# ============================================
# FUNÇÃO: BYPASS LICENÇA
# ============================================
bypass_licenca() {
    local pasta_base="$1"
    local encontrados=0
    local todas_pastas=()
    
    for pasta in "$pasta_base/smali" "$pasta_base/smali_classes"*; do
        [ -d "$pasta" ] && todas_pastas+=("$pasta")
    done
    
    log "INFO" "A aplicar bypass de licença..."
    
    for pasta_smali in "${todas_pastas[@]}"; do
        for PALAVRA in "${PALAVRAS_LICENCA[@]}"; do
            mapfile -t ficheiros < <(grep -l -r "$PALAVRA" "$pasta_smali" --include="*.smali" 2>/dev/null)
            
            for F in "${ficheiros[@]}"; do
                log "SUCCESS" "Bypass em: ${F#$pasta_base/}"
                ((encontrados++))
                
                # Versão segura: substituir corpo do método
                sed -i '/\.method.*checkLicense()Z/,/\.end method/c\
.method public checkLicense()Z\
    const/4 v0, 0x1\
    return v0\
.end method' "$F"
                
                sed -i '/\.method.*verifyLicense()Z/,/\.end method/c\
.method public verifyLicense()Z\
    const/4 v0, 0x1\
    return v0\
.end method' "$F"
                
                sed -i '/\.method.*isLicensed()Z/,/\.end method/c\
.method public isLicensed()Z\
    const/4 v0, 0x1\
    return v0\
.end method' "$F"
            done
        done
    done
    
    TOTAL_MODIFICACOES=$((TOTAL_MODIFICACOES + encontrados))
    return $encontrados
}

# ============================================
# FUNÇÃO: MARCA D'ÁGUA (TOAST)
# ============================================
adicionar_watermark() {
    local pasta_base="$1"
    local main_activity=""
    
    # Procurar MainActivity
    for pasta in "$pasta_base/smali" "$pasta_base/smali_classes"*; do
        [ -d "$pasta" ] || continue
        activity=$(find "$pasta" -name "*MainActivity.smali" | head -1)
        [ -n "$activity" ] && main_activity="$activity" && break
    done
    
    if [ -z "$main_activity" ]; then
        log "WARN" "MainActivity não encontrada"
        return 1
    fi
    
    log "SUCCESS" "MainActivity: ${main_activity#$pasta_base/}"
    
    # Procurar onCreate
    linha_oncreate=$(grep -n "\.method.*onCreate" "$main_activity" | head -1 | cut -d: -f1)
    [ -z "$linha_oncreate" ] && log "ERROR" "onCreate não encontrado" && return 1
    
    linha_return=$(tail -n +$linha_oncreate "$main_activity" | grep -n "return-void" | head -1 | cut -d: -f1)
    linha_absoluta=$((linha_oncreate + linha_return - 1))
    
    toast_code='
    # ===== DIYOO-HACK =====
    const-string v10, "'"$WATERMARK_TITULO"'"
    const/4 v11, 0x1
    invoke-static {p0, v10, v11}, Landroid/widget/Toast;->makeText(Landroid/content/Context;Ljava/lang/CharSequence;I)Landroid/widget/Toast;
    move-result-object v10
    invoke-virtual {v10}, Landroid/widget/Toast;->show()V
    # ===== FIM =====
'
    
    sed -i "${linha_absoluta}i\\$toast_code" "$main_activity"
    sed -i 's/\.registers [0-9]\+/.registers 16/' "$main_activity"
    
    log "SUCCESS" "Toast adicionado!"
    TOTAL_MODIFICACOES=$((TOTAL_MODIFICACOES+1))
    return 0
}

# ============================================
# FUNÇÃO: PROCESSAR APK
# ============================================
processar_apk() {
    local APK="$1"
    local modo="$2"
    local NOME=$(basename "$APK" .apk)
    local NOME_BASE="${NOME%.*}"
    local PASTA="$OUTPUT_DIR/${NOME_BASE}_$TIMESTAMP"
    
    # Reset contadores para este APK
    TOTAL_MODIFICACOES=0
    TOTAL_AVISOS=0
    TOTAL_ERROS=0
    
    log "INFO" "========================================"
    log "INFO" "A processar: $NOME_BASE.apk"
    log "INFO" "========================================"
    
    # 1. Backup
    if [ "$BACKUP" = true ]; then
        cp "$APK" "$BACKUP_DIR/${NOME_BASE}_original_$TIMESTAMP.apk"
        log "SUCCESS" "Backup criado"
    fi
    
    # 2. Extrair
    log "INFO" "A extrair APK..."
    apktool d "$APK" -o "$PASTA" -f >> "$LOG_FILE" 2>&1
    if [ $? -ne 0 ]; then
        log "ERROR" "Falha na extração"
        return 1
    fi
    log "SUCCESS" "APK extraído"
    
    # 3. Detetar proteções
    PROTECoes=($(detetar_protecoes "$PASTA"))
    
    # 4. Modificações
    if [ "$BYPASS_LICENCA" = true ]; then
        bypass_licenca "$PASTA"
    fi
    
    case $modo in
        "premium") processar_palavras "$PASTA" "premium" ;;
        "ads") processar_palavras "$PASTA" "ads" ;;
        "analytics") processar_palavras "$PASTA" "analytics" ;;
        "completo")
            processar_palavras "$PASTA" "premium"
            processar_palavras "$PASTA" "ads"
            processar_palavras "$PASTA" "analytics"
            ;;
    esac
    
    if [ "$ADICIONAR_WATERMARK" = true ]; then
        adicionar_watermark "$PASTA"
    fi
    
    # 5. Recompilar
    log "INFO" "A recompilar APK..."
    apktool b "$PASTA" -o "$OUTPUT_DIR/${NOME_BASE}_temp.apk" >> "$LOG_FILE" 2>&1
    if [ $? -ne 0 ]; then
        log "ERROR" "Falha na recompilação"
        return 1
    fi
    log "SUCCESS" "APK recompilado"
    
    # 6. Assinar
    if command -v apksigner &> /dev/null && [ "$ASSINAR" = true ]; then
        log "INFO" "A assinar APK..."
        if [ -f ~/.android/debug.keystore ]; then
            apksigner sign --ks ~/.android/debug.keystore --ks-pass pass:android \
                "$OUTPUT_DIR/${NOME_BASE}_temp.apk" >> "$LOG_FILE" 2>&1
            mv "$OUTPUT_DIR/${NOME_BASE}_temp.apk" "$OUTPUT_DIR/${NOME_BASE}_mod_$TIMESTAMP.apk"
            log "SUCCESS" "APK assinado"
        else
            log "WARN" "Keystore não encontrado. APK não assinado."
            mv "$OUTPUT_DIR/${NOME_BASE}_temp.apk" "$OUTPUT_DIR/${NOME_BASE}_mod_$TIMESTAMP.apk"
        fi
    else
        mv "$OUTPUT_DIR/${NOME_BASE}_temp.apk" "$OUTPUT_DIR/${NOME_BASE}_mod_$TIMESTAMP.apk"
        log "WARN" "APK não assinado"
    fi
    
    # 7. Limpar cache
    if [ "$LIMPAR_CACHE" = true ]; then
        rm -rf "$PASTA"
        log "INFO" "Cache limpo"
    fi
    
    log "SUCCESS" "APK final: ${NOME_BASE}_mod_$TIMESTAMP.apk"
    
    # Estatísticas
    echo ""
    log "INFO" "📊 Estatísticas:"
    log "INFO" "   • Modificações: $TOTAL_MODIFICACOES"
    log "INFO" "   • Avisos: $TOTAL_AVISOS"
    log "INFO" "   • Erros: $TOTAL_ERROS"
    [ ${#PROTECoes[@]} -gt 0 ] && log "WARN" "   • Proteções: ${PROTECoes[*]}"
    
    return 0
}

# ============================================
# MENU PRINCIPAL - DIYOO-HACK (APK PRIMEIRO)
# ============================================
menu_principal() {
    while true; do
        # ===== PASSO 1: ESCOLHER APK =====
        clear
        echo -e "${VERMELHO_CLARO}╔══════════════════════════════════════════════════════════╗${NC}"
        echo -e "${VERMELHO_CLARO}║${BRANCO}              🔥 DIYOO-HACK v$VERSAO 🔥                ${VERMELHO_CLARO}║${NC}"
        echo -e "${VERMELHO_CLARO}║${CINZA}              Escolhe um APK para modificar            ${VERMELHO_CLARO}║${NC}"
        echo -e "${VERMELHO_CLARO}╚══════════════════════════════════════════════════════════╝${NC}"
        echo ""
        
        selecionar_apk || { 
            echo -e "${AMARELO}Nenhum APK encontrado. Pressiona Enter para sair.${NC}"
            read
            exit 1
        }
        
        # APK escolhido guardado em $SELECTED_APK
        
        # ===== PASSO 2: MOSTRAR MENU DE OPÇÕES =====
        while true; do
            clear
            echo -e "${VERMELHO_CLARO}╔══════════════════════════════════════════════════════════╗${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}              🔥 DIYOO-HACK v$VERSAO 🔥                ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}║${CINZA}         APK: ${SELECTED_APK##*/}        ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}╠══════════════════════════════════════════════════════════╣${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [1] 🔓 Desbloquear Premium/VIP                        ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [2] 🚫 Remover Anúncios                                ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [3] 📊 Remover Analytics                               ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [4] ⚡ Modo Completo (Premium + Ads + Analytics)       ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [5] 🔐 Bypass de Licença                               ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [6] 💧 Adicionar Marca d\'Água (Toast)                  ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}╠══════════════════════════════════════════════════════════╣${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [7] 🔄 Escolher outro APK                              ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}║${BRANCO}  [0] ❌ Sair                                            ${VERMELHO_CLARO}║${NC}"
            echo -e "${VERMELHO_CLARO}╚══════════════════════════════════════════════════════════╝${NC}"
            echo ""
            echo -n "👉 Escolhe uma opção: "
            read opcao
            
            case $opcao in
                [1-6])
                    validar_dependencias || { sleep 2; continue; }
                    
                    # Reset de flags
                    BYPASS_LICENCA=false
                    ADICIONAR_WATERMARK=false
                    
                    case $opcao in
                        1) processar_apk "$SELECTED_APK" "premium" ;;
                        2) processar_apk "$SELECTED_APK" "ads" ;;
                        3) processar_apk "$SELECTED_APK" "analytics" ;;
                        4) processar_apk "$SELECTED_APK" "completo" ;;
                        5) BYPASS_LICENCA=true; processar_apk "$SELECTED_APK" "completo" ;;
                        6) ADICIONAR_WATERMARK=true; processar_apk "$SELECTED_APK" "completo" ;;
                    esac
                    
                    echo ""
                    echo -n "Pressiona Enter para voltar ao menu..."
                    read
                    ;;
                7)
                    # Sai do submenu para escolher outro APK
                    break
                    ;;
                0)
                    log "INFO" "DIYOO-HACK encerrado"
                    echo -e "${VERDE}👋 Até à próxima!${NC}"
                    exit 0
                    ;;
                *)
                    log "ERROR" "Opção inválida"
                    sleep 1
                    ;;
            esac
        done
    done
}

# ============================================
# INÍCIO
# ============================================
clear
log "INFO" "DIYOO-HACK iniciado - Versão $VERSAO"
menu_principal
