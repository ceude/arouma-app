# أرومة · Arouma

Ailenin isimlerinden baskı kalitesinde soy ağacı tablosu yapan iPhone uygulaması. Arapça, Türkçe ve İngilizce çalışır. Bütün isimler telefonda kalır; sunucu, hesap ve takip yoktur.

## Telefona kurmak (Mac ile)

1. Bu sayfanın sağındaki **Releases** bölümünden `Arouma-Xcode.zip` dosyasını indir ve çift tıklayıp aç.
2. Klasörün içindeki **Arouma.xcodeproj** dosyasına çift tıkla. Xcode açılır.
3. Solda en üstteki **Arouma**'ya, ortada **TARGETS** altındaki **Arouma**'ya, üstte **Signing & Capabilities**'e tıkla. **Team** kutusundan kendi Apple hesabını seç. Hesap listede yoksa **Add an Account…** ile gir.
4. iPhone'u kabloyla bağla, telefonda "Bu bilgisayara güven" de. Xcode'un üstündeki cihaz listesinden telefonunu seç.
5. ▶ düğmesine bas. İlk seferde telefon "Geliştirici Modu" isterse: Ayarlar › Gizlilik ve Güvenlik › Geliştirici Modu.

"Bundle Identifier" başkası tarafından alınmış derse, aynı sayfadaki `com.arouma.app` yazısını kendine özel bir isimle değiştir (örneğin sonuna bir kelime ekle).

Xcode'dan açılan uygulamada satın alma denemesi gerçek para çekmez; fiyatlar `App/Config/Arouma.storekit` dosyasındaki deneme fiyatlarıdır.

## Mağazaya koymadan önce Apple tarafında yapılacaklar

- App Store Connect'te uygulamayı oluştur (Bundle Identifier projedekiyle aynı olmalı).
- Ücretli uygulama sözleşmesini ve banka bilgisini doldur (Business bölümü).
- Yedi adet "Non-Consumable" ürün aç. Ürün kimlikleri: `arouma.art.mahtut`, `arouma.art.najd`, `arouma.art.sadu`, `arouma.art.layl`, `arouma.art.shamsa`, `arouma.art.nakhla`, `arouma.art.all`.
- Fiyatlar: tek tablo 74,99 SAR · 74,99 AED · 799,99 TL · diğer ülkeler 19,99 USD. Altısı birden 149,99 SAR · 149,99 AED · 1.599,99 TL · 39,99 USD.
- Xcode'da **Product › Archive**, sonra **Distribute App** ile gönder.

## Klasörler

| Klasör | İçinde ne var |
|---|---|
| `App` | Ekranlar, satın alma, resimler, üç dildeki metinler |
| `Core` | Aile bilgisi: kayıt, yapıştırılan listeyi ve Excel'i okuma, akrabalık, hicri tarih, dal gönderme, yedek |
| `Engine` | Tabloları çizen motor (C++) ve yazı tipleri |
| `Reference` | Motorun karşılaştırıldığı ilk çizim programları |
| `scripts` | Motoru derleme, ekran resimleri alma |
| `project.yml` | Xcode projesinin tarifi |

## Kodda değişiklikten sonra

GitHub'da **Actions › iPhone › Run workflow** düğmesi uygulamayı bir Mac'te derler, her sayfanın resmini `ci-results` dalına koyar ve Releases'teki zip dosyasını yeniler. Kendiliğinden her gönderimde çalışmaz.

Kendi Mac'inde sıfırdan derlemek için:

```bash
brew install cmake xcodegen
```

```bash
./scripts/build-engine.sh && xcodegen generate && open Arouma.xcodeproj
```

Testler:

```bash
cd Core && swift test
```

## Kullanılan açık kaynaklar

Skia (BSD), HarfBuzz (MIT), Clipper2 (Boost), nlohmann/json (MIT). Yazı tipleri SIL Open Font License ile kullanılır; lisans metinleri `Engine/fonts/licenses` ve `App/Resources/Fonts` içindedir.
