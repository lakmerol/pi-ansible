# Raspberry Pi DevOps

60 adet Raspberry Pi cihazının güvenlik sıkılaştırmasını ve uygulama deploy sürecini otomatikleştiren Ansible projesi.

## Proje Amacı

Bu proje iki ana işlevi yerine getirir:

1. **Güvenlik Sıkılaştırma** — Fabrika ayarlarındaki Raspberry Pi cihazlarında SSH güvenliğini sağlar, yeni bir sudo kullanıcısı oluşturur ve varsayılan `pi` kullanıcısını devre dışı bırakır.
2. **Uygulama Deployment** — GitHub'daki uygulamayı tüm cihazlara otomatik olarak dağıtır ve systemd service üzerinden yönetir.

## Proje Yapısı

```
raspberry-devops/
├── ansible.cfg                         # Ansible konfigürasyonu
├── Makefile                            # Kısayol komutları
├── inventory/
│   └── inventory.ini                   # Cihaz listesi (depo1 + depo2)
├── group_vars/
│   ├── all.yml                         # Genel değişkenler
│   └── vault.yml                       # Hassas veriler (şifreli)
├── playbooks/
│   ├── secure.yml                      # Güvenlik playbook'u
│   └── deploy.yml                      # Deploy playbook'u
└── roles/
    ├── security/
    │   ├── tasks/main.yml              # SSH hardening, kullanıcı yönetimi
    │   └── handlers/main.yml           # SSHD reload handler
    └── deploy/
        ├── tasks/main.yml              # Git clone/pull, servis yönetimi
        ├── handlers/main.yml           # Systemd reload handler
        └── templates/app.service.j2    # Systemd service şablonu
```

## Gereksinimler

Control node (bu projeyi çalıştıracağınız makine) üzerinde:

- Ansible >= 2.14
- Python 3.8+
- `sshpass` (ilk bağlantıda password auth için)
- SSH key pair (fleet yönetimi için)

```bash
# Ubuntu/Debian
sudo apt update && sudo apt install -y ansible sshpass

# macOS
brew install ansible hudochenkov/sshpass/sshpass
```

## Kurulum

### 1. Projeyi Klonla

```bash
git clone https://github.com/erol/raspberry-devops.git
cd raspberry-devops
```

### 2. SSH Key Pair Oluştur

Fleet yönetimi için ayrı bir SSH key pair oluşturun:

```bash
ssh-keygen -t rsa -b 4096 -f ~/.ssh/id_rsa_rpi_fleet -C "rpi-fleet-admin"
```

### 3. Inventory Dosyasını Düzenle

`inventory/inventory.ini` dosyasındaki IP adreslerini kendi cihazlarınıza göre güncelleyin.

### 4. Vault Yapılandırması

Hassas verileri şifreli olarak saklayın:

```bash
# Vault parolasını bir dosyaya kaydedin (git'e commit edilmez)
echo "GucluBirParola123!" > .vault_password
chmod 600 .vault_password

# Deploy kullanıcısı için password hash oluşturun
python3 -c "from passlib.hash import sha512_crypt; print(sha512_crypt.using(rounds=5000).hash('KullanicininParolasi'))"

# Vault dosyasındaki placeholder'ları gerçek değerlerle değiştirin
nano group_vars/vault.yml

# Vault dosyasını şifreleyin
make vault-encrypt
```

### 5. GitHub Deploy Key

Repo'ya SSH ile erişim için deploy key oluşturun:

```bash
ssh-keygen -t ed25519 -f /tmp/github_deploy_key -C "rpi-fleet-deploy"
```

Public key'i (`/tmp/github_deploy_key.pub`) GitHub repo ayarlarında **Settings → Deploy Keys** bölümüne ekleyin. Private key içeriğini `vault.yml` dosyasındaki `vault_github_deploy_key` alanına yapıştırın.

## Kullanım

### İlk Çalıştırma — Güvenlik Sıkılaştırma

Fabrika ayarlarındaki cihazlara `pi` kullanıcısı ve password ile bağlanarak güvenliği sağlar:

```bash
# Tüm cihazlarda çalıştır
make secure

# Dry-run (değişiklik uygulamadan test et)
make check-secure

# Sadece belirli bir cihazda çalıştır
ansible-playbook playbooks/secure.yml --limit rpi-d1-001

# Sadece Depo 1'de çalıştır
make secure-depo1
```

Bu adım şunları yapar:
- `erol` kullanıcısını oluşturur (passwordless sudo)
- SSH public key'i `authorized_keys`'e ekler
- SSH password authentication'ı kapatır
- Root login'i kapatır
- Sadece `erol` kullanıcısının SSH erişimine izin verir
- `pi` kullanıcısını devre dışı bırakır
- UFW firewall kurar ve etkinleştirir
- Fail2Ban kurar

### Secure Sonrası — Inventory Güncelleme

Secure tamamlandıktan sonra `inventory/inventory.ini` dosyasında bağlantı bilgilerini güncelleyin:

```ini
# ESKİ (yorum satırına alın):
# [raspberries:vars]
# ansible_user=pi
# ansible_ssh_pass={{ vault_pi_ssh_password }}

# YENİ (yorumu kaldırın):
[raspberries:vars]
ansible_user=erol
ansible_ssh_private_key_file=~/.ssh/id_rsa_rpi_fleet
```

### Uygulama Deploy

GitHub'daki uygulamayı cihazlara dağıtır:

```bash
# Tüm cihazlara deploy
make deploy

# Dry-run
make check-deploy

# Sadece Depo 2'ye deploy
make deploy-depo2
```

Bu adım şunları yapar:
- Git repo'yu clone eder (ilk sefer) veya pull yapar (güncelleme)
- Python bağımlılıklarını kurar (`requirements.txt` varsa)
- Systemd service dosyasını oluşturur
- Uygulamayı başlatır/yeniden başlatır

### Diğer Komutlar

```bash
make help              # Tüm komutları listele
make ping              # Tüm cihazlara ping at
make service-status    # Uygulama durumunu kontrol et
make list-hosts        # Inventory'deki host'ları listele
make facts             # Cihaz bilgilerini topla
make clean             # Geçici dosyaları temizle
```

## Vault Kullanımı

Hassas veriler (parolalar, SSH key'ler) `group_vars/vault.yml` dosyasında Ansible Vault ile şifrelenmiş olarak saklanır.

### Vault Komutları

```bash
make vault-encrypt     # Dosyayı şifrele
make vault-edit        # Şifreli dosyayı düzenle
make vault-decrypt     # Dosyanın şifresini çöz (dikkatli kullanın)
make vault-rekey       # Vault parolasını değiştir
```

### Vault Değişkenleri

| Değişken | Açıklama |
|---|---|
| `vault_pi_ssh_password` | Pi kullanıcısının SSH parolası |
| `vault_deploy_user_password` | Erol kullanıcısının SHA-512 hash'lenmiş parolası |
| `vault_github_deploy_key` | GitHub SSH deploy key (private) |

### Vault Password Dosyası

`ansible.cfg` dosyasında `vault_password_file = .vault_password` tanımlıdır. Bu dosya `.gitignore`'da olduğu için repo'ya dahil edilmez. Her control node'da bu dosyayı oluşturmanız gerekir:

```bash
echo "VaultParolaniz" > .vault_password
chmod 600 .vault_password
```

Alternatif olarak her komut çalıştırırken `--ask-vault-pass` parametresi kullanılabilir.

## Mimari Kararlar

- **serial: 5/10** — Aynı anda tüm cihazları güncellemek yerine küçük gruplar halinde çalışır. Bir hata olursa tüm fleet etkilenmez.
- **SSHD reload vs restart** — SSH konfigürasyon değişikliklerinde `reload` kullanılır. Bu mevcut bağlantıları koparmadan yeni ayarları yükler.
- **SSH key doğrulama** — `pi` kullanıcısı devre dışı bırakılmadan önce yeni kullanıcının SSH key ile bağlanabildiği doğrulanır.
- **sshd_config validate** — Her SSHD değişikliğinden önce syntax kontrolü yapılır. Hatalı config SSH erişimini kilitleyebilir.
- **Systemd service** — Uygulama `pkill`/`nohup` yerine systemd ile yönetilir. Otomatik restart, log yönetimi ve güvenlik sandbox'ı sağlar.

## Sorun Giderme

**Bağlantı hatası (secure sonrası):**
```bash
# SSH key bağlantısını test edin
ssh -i ~/.ssh/id_rsa_rpi_fleet erol@192.168.10.101
```

**Vault parolası hatası:**
```bash
# .vault_password dosyasının var ve doğru olduğundan emin olun
cat .vault_password
```

**Belirli bir cihazda debug:**
```bash
ansible-playbook playbooks/deploy.yml --limit rpi-d1-001 -vvv
```

**Servis loglarını kontrol et (cihaz üzerinde):**
```bash
journalctl -u aframe-app -f --no-pager
```

## Lisans

MIT
