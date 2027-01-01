# names.sh: what each program answers, and which of OpenSSL's libraries it names
for name in plain digest tls; do
  app=$(echo yo-out/*/bin/$name)
  echo "$name: $("$app"), names:$(for lib in ssl crypto; do grep -aqE "lib$lib\.(so|[0-9.]*dylib)" "$app" && printf ' %s' $lib; done)"
done
