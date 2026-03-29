# =============================================================================
# Raspberry Pi DevOps - Makefile
# =============================================================================
# Kullanım: make <komut>
# =============================================================================

.PHONY: help secure deploy ping check-secure check-deploy vault-encrypt vault-edit clean

# Varsayılan hedef
.DEFAULT_GOAL := help

# Renkler
GREEN  := \033[0;32m
YELLOW := \033[0;33m
RED    := \033[0;31m
NC     := \033[0m

# Değişkenler
ANSIBLE_PLAYBOOK := ansible-playbook
SECURE_PLAYBOOK  := playbooks/secure.yml
DEPLOY_PLAYBOOK  := playbooks/deploy.yml
VAULT_FILE       := group_vars/vault.yml

# ─────────────────────────────────────────────────────────────────────────────
# Yardım
# ─────────────────────────────────────────────────────────────────────────────
help: ## Bu yardım mesajını göster
	@echo ""
	@echo "$(GREEN)Raspberry Pi DevOps - Komutlar$(NC)"
	@echo "──────────────────────────────────────────"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(YELLOW)%-20s$(NC) %s\n", $$1, $$2}'
	@echo ""

# ─────────────────────────────────────────────────────────────────────────────
# Ana Komutlar
# ─────────────────────────────────────────────────────────────────────────────
secure: ## Güvenlik sıkılaştırma playbook'unu çalıştır (ilk kurulum)
	@echo "$(GREEN)▶ Güvenlik sıkılaştırma başlıyor...$(NC)"
	$(ANSIBLE_PLAYBOOK) $(SECURE_PLAYBOOK)

deploy: ## Deploy playbook'unu çalıştır (uygulama güncelleme)
	@echo "$(GREEN)▶ Deploy başlıyor...$(NC)"
	$(ANSIBLE_PLAYBOOK) $(DEPLOY_PLAYBOOK)

# ─────────────────────────────────────────────────────────────────────────────
# Kontrol & Test Komutları
# ─────────────────────────────────────────────────────────────────────────────
ping: ## Tüm cihazlara ping at
	@echo "$(GREEN)▶ Tüm cihazlara ping atılıyor...$(NC)"
	ansible raspberries -m ping

check-secure: ## Secure playbook'u dry-run olarak çalıştır
	@echo "$(YELLOW)▶ Secure dry-run (değişiklik uygulanmaz)...$(NC)"
	$(ANSIBLE_PLAYBOOK) $(SECURE_PLAYBOOK) --check --diff

check-deploy: ## Deploy playbook'u dry-run olarak çalıştır
	@echo "$(YELLOW)▶ Deploy dry-run (değişiklik uygulanmaz)...$(NC)"
	$(ANSIBLE_PLAYBOOK) $(DEPLOY_PLAYBOOK) --check --diff

# ─────────────────────────────────────────────────────────────────────────────
# Hedefli Çalıştırma
# ─────────────────────────────────────────────────────────────────────────────
secure-depo1: ## Sadece Depo 1'de secure çalıştır
	$(ANSIBLE_PLAYBOOK) $(SECURE_PLAYBOOK) --limit depo1

secure-depo2: ## Sadece Depo 2'de secure çalıştır
	$(ANSIBLE_PLAYBOOK) $(SECURE_PLAYBOOK) --limit depo2

deploy-depo1: ## Sadece Depo 1'e deploy yap
	$(ANSIBLE_PLAYBOOK) $(DEPLOY_PLAYBOOK) --limit depo1

deploy-depo2: ## Sadece Depo 2'ye deploy yap
	$(ANSIBLE_PLAYBOOK) $(DEPLOY_PLAYBOOK) --limit depo2

# ─────────────────────────────────────────────────────────────────────────────
# Vault Yönetimi
# ─────────────────────────────────────────────────────────────────────────────
vault-encrypt: ## Vault dosyasını şifrele
	@echo "$(GREEN)▶ Vault dosyası şifreleniyor...$(NC)"
	ansible-vault encrypt $(VAULT_FILE)

vault-edit: ## Vault dosyasını düzenle
	ansible-vault edit $(VAULT_FILE)

vault-decrypt: ## Vault dosyasını geçici olarak çöz
	@echo "$(RED)⚠ Dikkat: Hassas veriler düz metin olarak görünecek!$(NC)"
	ansible-vault decrypt $(VAULT_FILE)

vault-rekey: ## Vault parolasını değiştir
	ansible-vault rekey $(VAULT_FILE)

# ─────────────────────────────────────────────────────────────────────────────
# Bilgi & Bakım
# ─────────────────────────────────────────────────────────────────────────────
facts: ## Cihaz bilgilerini topla
	ansible raspberries -m setup --tree ./facts_output

list-hosts: ## Inventory'deki tüm host'ları listele
	ansible-inventory --list --yaml

service-status: ## Uygulama servis durumunu kontrol et
	ansible raspberries -m systemd -a "name=aframe-app"

clean: ## Geçici dosyaları temizle
	@echo "$(YELLOW)▶ Geçici dosyalar temizleniyor...$(NC)"
	rm -rf .facts_cache/ .retry/ facts_output/ ansible.log
	@echo "$(GREEN)✓ Temizlendi.$(NC)"
