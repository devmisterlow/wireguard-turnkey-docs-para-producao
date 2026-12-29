# 14 — Backup e Restauração

## O que deve entrar no backup (armazenado SOMENTE em local protegido)

- Diretório `/etc/wireguard/` completo (permissões preservadas via `cp -a` / `tar -p`).
- Regras ativas do firewall (`nft list ruleset`) e arquivo `/etc/nftables.conf` / `/etc/nftables.d/`.
- Parâmetros `sysctl` relevantes (`/etc/sysctl.d/99-wireguard.conf`).
- Manifest de integridade (`sha256sum`) dos arquivos copiados.

> **NUNCA** envie backups de `/etc/wireguard` para o GitHub, pastas públicas ou chat (contêm chaves privadas reais!). Armazene em `/root/backup-wg` (`chmod 700`) e, fora do servidor, somente **criptografado** (ex.: `gpg` ou mídia offline protegida).

## Executar backup automatizado — **[SERVIDOR]**

```bash
bash scripts/backup.sh --dry-run
bash scripts/backup.sh
```
- **O que faz:** com `--dry-run`, apenas mostra o que seria copiado sem criar arquivos; sem a flag, cria backup com timestamp em `/root/backup-wg/<timestamp>/` com permissão `700` e manifest `SHA256SUMS`.
- **Verificação:** `ls -la /root/backup-wg` e `sha256sum -c /root/backup-wg/<timestamp>/SHA256SUMS` dentro do diretório protegido.

## Procedimento de restauração (Rollback) — **[SERVIDOR]**

Substitua `<TIMESTAMP>` pelo diretório desejado:

```bash
cp -a "/root/backup-wg/<TIMESTAMP>/wireguard/wg0.conf" /etc/wireguard/wg0.conf && chmod 600 /etc/wireguard/wg0.conf && systemctl restart wg-quick@wg0 && systemctl is-active wg-quick@wg0 && ip -4 addr show dev wg0
```
- **Para restaurar também o firewall:** valide antes com `nft -c -f` o ruleset salvo antes de aplicar (não aplique às cegas via SSH).
- **Recomendação:** teste o procedimento de restauração em ambiente não produtivo antes de classificar o sistema como pronto para produção.
