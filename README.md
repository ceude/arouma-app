# أرومة · Arouma

Ailenin isimlerinden baskı kalitesinde soy ağacı tablosu yapan iPhone uygulaması. Arapça, Türkçe ve İngilizce çalışır. Bütün isimler telefonda kalır; sunucu, hesap ve takip yoktur.

## Telefona kurmak (Mac ile)

1. Bu sayfanın sağındaki **Releases** bölümünden `Arouma-Xcode.zip` dosyasını indir ve çift tıklayıp aç.
2. Klasörün içindeki **Arouma.xcodeproj** dosyasına çift tıkla. Xcode açılır.
3. Solda en üstteki **Arouma**'ya, ortada **TARGETS** altındaki **Arouma**'ya, üstte **Signing & Capabilities**'e tıkla. **Team** kutusundan kendi Apple hesabını seç. Hesap listede yoksa **Add an Account…** ile gir.
4. iPhone'u kabloyla bağla, telefonda "Bu bilgisayara güven" de. Xcode'un üstündeki cihaz listesinden telefonunu seç.
5. ▶ düğmesine bas. İlk seferde telefon "Geliştirici Modu" isterse: Ayarlar › Gizlilik ve Güvenlik › Geliştirici Modu.

"Bundle Identifier" başkası tarafından alınmış derse, aynı sayfadaki `com.ceude.arouma` yazısını kendine özel bir isimle değiştir (örneğin sonuna bir kelime ekle).

Xcode'dan açılan uygulamada satın alma denemesi gerçek para çekmez; fiyatlar `App/Config/Arouma.storekit` dosyasındaki deneme fiyatlarıdır.

## TestFlight'a göndermek (Mac gerekmez)

1. Bu repoda **Settings › Secrets and variables › Actions › New repository secret** ile üç anahtar ekle: `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` (`.p8` dosyasının tüm içeriği). Aynı Apple hesabının diğer uygulamalarında kullanılan anahtar burada da geçerlidir.
2. App Store Connect'te uygulamayı bir kez elle oluştur: **Apps › + › New App**, dil Arabic, Bundle ID `com.ceude.arouma`, SKU `arouma`.
3. **Actions › TestFlight › Run workflow**. Derleme numarası kendiliğinden artar. Eksik bir şey varsa ilk adım bunu birkaç saniyede söyler.

## Mağazaya koymadan önce Apple tarafında yapılacaklar

- App Store Connect'te uygulamayı oluştur (Bundle Identifier projedekiyle aynı olmalı).
- Ücretli uygulama sözleşmesini ve banka bilgisini doldur (Business bölümü).
- Yedi adet "Non-Consumable" ürün aç. Ürün kimlikleri: `arouma.art.mahtut`, `arouma.art.najd`, `arouma.art.sadu`, `arouma.art.layl`, `arouma.art.shamsa`, `arouma.art.nakhla`, `arouma.art.all`.
- Fiyatlar: tek tablo 74,99 SAR · 74,99 AED · 799,99 TL · diğer ülkeler 19,99 USD. Altısı birden 109,99 SAR · 109,99 AED · 1.199,99 TL · 29,99 USD.
- Mağaza metinleri üç dilde hazır: [Store/magaza-metinleri.md](Store/magaza-metinleri.md).
- Mağaza görselleri hazır: `Store/pictures/ar`, `tr` ve `en` klasörlerindeki dokuzar resmi, numara sırasıyla, ilgili dilin **iPhone 6.9" Display** bölümüne sürükle. Diğer iPhone boyları için ayrı resim gerekmez.
- **Pricing and Availability** sayfasının altında "iPhone and iPad Apps on Apple Silicon Macs" ve "Apple Vision Pro" seçeneklerini **kapat**. Dosyaları Mac'te kurcalamak telefondakinden kolaydır.
- **Gizlilik sayfasını açmak** (Apple zorunlu tutar): GitHub'da `arouma-site` adlı yeni ve **herkese açık** küçük bir repo aç, `docs` klasörünün içindekileri oraya yükle (**Add file › Upload files**). O repoda **Settings › Pages**, "Branch" olarak `main` seç, **Save**. Birkaç dakika sonra çıkan adresi App Store Connect'te hem "Privacy Policy URL" hem "Support URL" alanına yaz.
- **Bu repoyu gizli yap**: **Settings › General**, en alttaki "Danger Zone" bölümünde **Change visibility › Make private**. Bkz. "Çalınmaya karşı koruma".
- Xcode'da **Product › Archive**, sonra **Distribute App** ile gönder.

## Tabloların teklif edildiği an

Aile adı yazılınca altı tablo o adla bir kez gösterilir; ağaç 12 isme ulaşınca bir kez daha. Sayfa her zaman kapatılabilir. Akrabasından dal alan, daha önce satın alan ya da mağaza fiyatlarına ulaşamayan kişi bu sayfayı görmez. Kuralı: `App/Sources/Model/Offer.swift`, görünüşü: `App/Sources/Views/OfferView.swift`.

## Çalınmaya karşı koruma

- Bir tablo satın alınmadan önce, ailenin isimlerini taşıyan her resimde filigran vardır. Biri bütün tabloyu ekran ekran toplasa bile eline filigranlı ve baskının yarısından düşük çözünürlükte bir resim geçer. Bu kural ekranlara tek tek yazılmamıştır; resmi veren tek yerdedir (`Shopping.look`), oradan geçmeden resim alınamaz.
- Ağaç sayfası ilk satın almaya kadar hafif filigranlıdır; isimler rahat okunur.
- Baskı dosyası, WhatsApp görseli ve duvar kâğıdı yalnız satın alınan tablo için üretilir. Filigransız hiçbir şey önceden hazırlanıp telefonda saklanmaz.
- Satın alma bilgisi Apple'ın imzasıyla doğrulanır, telefonun şifreli alanında (Keychain) durur. İade edilen tablo yeniden filigranlanır.
- Ekran görüntüsü engellenmez. Görüntüde yalnız filigranlı ve küçük resim vardır.
- **Repo herkese açık kaldıkça** kodu indiren biri uygulamayı kendisi derleyip satın alma adımını atlayabilir. Satışa çıkmadan önce repoyu gizli yap. Gizli repoda Mac derlemeleri ücretsiz dakikalardan on kat hızla düşer; o yüzden yalnız gerektiğinde çalıştır.

## Klasörler

| Klasör | İçinde ne var |
|---|---|
| `App` | Ekranlar, satın alma, resimler, üç dildeki metinler |
| `Core` | Aile bilgisi: kayıt, yapıştırılan listeyi ve Excel'i okuma, akrabalık, hicri tarih, dal gönderme, yedek |
| `Engine` | Tabloları çizen motor (C++) ve yazı tipleri |
| `Reference` | Motorun karşılaştırıldığı ilk çizim programları |
| `Store`, `docs` | Mağaza metinleri ve görselleri; gizlilik ve yardım sayfası |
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
