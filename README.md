IP-Projects module for Caddy
===========================

This package contains a DNS provider module for [Caddy](https://github.com/caddyserver/caddy). It solves ACME DNS-01 challenges with [IP-Projects](https://www.ip-projects.de), which also lets you obtain wildcard certificates.

It is a thin wrapper around [libdns-ipp](https://github.com/xendri/libdns-ipp), which uses the same IP-Projects ACME API as the official [certbot-dns-ipp](https://github.com/ipp-gmbh/certbot-dns-ipp) plugin. The API can only create and remove TXT records, so this module is meant for the ACME DNS challenge only, not for dynamic DNS or other record management.

## Caddy module name

```
dns.providers.ipp
```

## Building

```sh
xcaddy build --with github.com/xendri/caddy-dns-ipp
```

## Authenticating

Create an ACME API key in the IP-Projects customer portal. Keeping it in an environment variable such as `IPP_API_TOKEN` is recommended.

## Config examples

To use this module for the ACME DNS challenge, [configure the ACME issuer in your Caddy JSON](https://caddyserver.com/docs/json/apps/tls/automation/policies/issuer/acme/) like so:

```json
{
	"module": "acme",
	"challenges": {
		"dns": {
			"provider": {
				"name": "ipp",
				"api_token": "{env.IPP_API_TOKEN}"
			}
		}
	}
}
```

or with the Caddyfile:

```
# globally
{
	acme_dns ipp {env.IPP_API_TOKEN}
}
```

```
# one site
*.example.com {
	tls {
		dns ipp {
			api_token {env.IPP_API_TOKEN}
		}
		propagation_delay 60s
	}
}
```

New records can take a while to reach all IP-Projects nameservers. If challenges fail intermittently, set `propagation_delay` (about 60s has worked well) and consider `resolvers` pointing at a public resolver.

## Testing

```sh
IPP_API_TOKEN=... IPP_TEST_DOMAIN='*.ipp-e2e.example.com' mise run e2e
```

This builds Caddy with this module (and a local `../libdns-ipp` checkout, if present) and obtains a certificate from the Let's Encrypt **staging** CA via the DNS-01 challenge. No inbound connectivity is needed.
