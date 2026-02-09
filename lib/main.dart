import 'dart:convert'; // Verileri JSON'a çevirmek için
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart'; // Hafıza yönetimi
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const BesinTakipUygulamasi());
}

// Varsayılan Hedefler (Uygulama ilk açıldığında geçerli olanlar)
Map<String, double> varsayilanHedefler = {
  'kalori': 2000,
  'protein': 120,
  'karbonhidrat': 250,
  'yag': 70,
  'sodyum': 2300,
  'seker': 50,
  'lif': 30,
};

class BesinTakipUygulamasi extends StatelessWidget {
  const BesinTakipUygulamasi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Besin Takip Pro',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00BFA5),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F7FA),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          centerTitle: true,
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleTextStyle: TextStyle(color: Colors.black87, fontSize: 20, fontWeight: FontWeight.bold),
          iconTheme: IconThemeData(color: Colors.black87),
        ),
      ),
      home: const AnaIskelet(),
    );
  }
}

class AnaIskelet extends StatefulWidget {
  const AnaIskelet({super.key});

  @override
  State<AnaIskelet> createState() => _AnaIskeletState();
}

class _AnaIskeletState extends State<AnaIskelet> {
  int _seciliSayfaIndex = 0;
  final List<Widget> _sayfalar = [const SayfaAna(), const SayfaProfil()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _sayfalar[_seciliSayfaIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _seciliSayfaIndex,
        onDestinationSelected: (int index) => setState(() => _seciliSayfaIndex = index),
        backgroundColor: Colors.white,
        elevation: 10,
        indicatorColor: Theme.of(context).colorScheme.primaryContainer,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Günlük Özet',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Hedefler',
          ),
        ],
      ),
    );
  }
}

// ================== 1. ANA SAYFA (HİBRİT SİSTEM) ==================

class SayfaAna extends StatefulWidget {
  const SayfaAna({super.key});

  @override
  State<SayfaAna> createState() => _SayfaAnaState();
}

class _SayfaAnaState extends State<SayfaAna> {
  DateTime seciliTarih = DateTime.now();
  List<Map<String, dynamic>> bugununYemekleri = []; // Yerel liste
  Map<String, double> mevcutHedefler = {...varsayilanHedefler}; // Hedefler
  bool veriYukleniyor = true;

  // Tarihi anahtar olarak kullanıyoruz (Örn: "2026-2-8")
  String get tarihAnahtari => "kayit_${seciliTarih.year}-${seciliTarih.month}-${seciliTarih.day}";

  @override
  void initState() {
    super.initState();
    _tumVerileriYukle();
  }

  // --- HAFIZA YÖNETİMİ (YENİLENMİŞ) ---
  
  Future<void> _tumVerileriYukle() async {
    setState(() => veriYukleniyor = true);
    final prefs = await SharedPreferences.getInstance();

    // --- 1. HEDEF YÜKLEME MANTIĞI (GÜNCELLENDİ) ---
    
    // A) Önce Genel/Varsayılan hedefleri hazırla
    Map<String, double> yuklenecekHedefler = {...varsayilanHedefler};
    String? genelHedefString = prefs.getString('kullanici_hedefleri');
    if (genelHedefString != null) {
      Map<String, dynamic> jsonHedef = jsonDecode(genelHedefString);
      yuklenecekHedefler = jsonHedef.map((key, value) => MapEntry(key, (value as num).toDouble()));
    }

    // B) Seçili güne özel bir hedef kaydedilmiş mi? (Tarihçeyi Koru)
    // Anahtar örn: "hedef_2026-2-9"
    String gunlukHedefKey = "hedef_${seciliTarih.year}-${seciliTarih.month}-${seciliTarih.day}";
    String? gunlukHedefString = prefs.getString(gunlukHedefKey);

    if (gunlukHedefString != null) {
      // Eğer o güne ait özel hedef varsa, onu kullan (Geçmiş değişmez)
      Map<String, dynamic> jsonHedef = jsonDecode(gunlukHedefString);
      yuklenecekHedefler = jsonHedef.map((key, value) => MapEntry(key, (value as num).toDouble()));
    } else {
      // Eğer o gün için özel hedef yoksa (Gelecek veya eski veri), genel hedefleri kullan.
      // İstersen burada "Görüntülediğim bu gün için genel hedefleri kilitle" diyebiliriz:
      // await prefs.setString(gunlukHedefKey, jsonEncode(yuklenecekHedefler)); 
      // Ama şimdilik sadece okuyalım, veriyi şişirmeyelim.
    }

    mevcutHedefler = yuklenecekHedefler;
    // ----------------------------------------------

    // 2. Günlük Yemeği Yükle (Eski kodun aynısı)
    String? kayitliYemekler = prefs.getString(tarihAnahtari);
    if (kayitliYemekler != null) {
      List<dynamic> decodeEdilmis = jsonDecode(kayitliYemekler);
      bugununYemekleri = decodeEdilmis.map((e) => e as Map<String, dynamic>).toList();
    } else {
      bugununYemekleri = [];
    }

    setState(() => veriYukleniyor = false);
  }

  Future<void> _yemekleriKaydet() async {
    final prefs = await SharedPreferences.getInstance();
    String jsonString = jsonEncode(bugununYemekleri);
    await prefs.setString(tarihAnahtari, jsonString);
    setState(() {}); 
  }

  void gunDegistir(int gunFarki) {
    setState(() {
      seciliTarih = seciliTarih.add(Duration(days: gunFarki));
    });
    _tumVerileriYukle(); 
  }

  Map<String, double> get toplamlar {
    double kalori = 0, protein = 0, karb = 0, yag = 0, seker = 0, lif = 0, sodyum = 0;
    for (var yemek in bugununYemekleri) {
      kalori += (yemek['kalori'] ?? 0);
      protein += (yemek['protein'] ?? 0);
      karb += (yemek['karb'] ?? 0);
      yag += (yemek['yag'] ?? 0);
      seker += (yemek['seker'] ?? 0);
      lif += (yemek['lif'] ?? 0);
      sodyum += (yemek['sodyum'] ?? 0);
    }
    return {
      'kalori': kalori, 'protein': protein, 'karb': karb, 'yag': yag,
      'seker': seker, 'lif': lif, 'sodyum': sodyum
    };
  }

  // --- YEMEK EKLEME MODÜLÜ ---
  void yemekEklePenceresiAc() {
    // Kontrolcüler
    final TextEditingController isimCtrl = TextEditingController();
    final TextEditingController gramCtrl = TextEditingController();
    final TextEditingController aramaCtrl = TextEditingController(); // Arama için yeni
    
    // Besin Değerleri
    final TextEditingController kaloriCtrl = TextEditingController();
    final TextEditingController proteinCtrl = TextEditingController();
    final TextEditingController karbCtrl = TextEditingController();
    final TextEditingController yagCtrl = TextEditingController();

    String seciliOgun = "Sabah Kahvaltısı";
    Map<String, dynamic>? secilenBesinReferansi;
    String? secilenBesinID; // Güncelleme/Silme için ID lazım

    final List<String> ogunler = [
      "Sabah Kahvaltısı", "Sabah Atıştırması", "Öğle Yemeği",
      "Öğle Atıştırması", "Akşam Yemeği", "Akşam Atıştırması"
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true, // Tam ekran hissiyatı
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            
            // Hesaplama Fonksiyonu
            void hesapla() {
              double girilenGram = double.tryParse(gramCtrl.text) ?? 0;
              if (secilenBesinReferansi != null && girilenGram > 0) {
                double refGram = (secilenBesinReferansi!['birim_gram'] ?? 100).toDouble();
                double oran = girilenGram / refGram;
                kaloriCtrl.text = ((secilenBesinReferansi!['kalori'] ?? 0) * oran).toStringAsFixed(1);
                proteinCtrl.text = ((secilenBesinReferansi!['protein'] ?? 0) * oran).toStringAsFixed(1);
                karbCtrl.text = ((secilenBesinReferansi!['karb'] ?? 0) * oran).toStringAsFixed(1); // Veritabanı adıyla eşleşmeli
                yagCtrl.text = ((secilenBesinReferansi!['yag'] ?? 0) * oran).toStringAsFixed(1);
              }
            }

            // Besin Silme Fonksiyonu
            void besiniSil(String docId) {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text("Besini Sil?"),
                  content: const Text("Bu besin veritabanından kalıcı olarak silinecek."),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("İptal")),
                    TextButton(
                      onPressed: () {
                        FirebaseFirestore.instance.collection('besinler').doc(docId).delete();
                        Navigator.pop(ctx);
                        setModalState(() {
                           secilenBesinReferansi = null; // Seçimi temizle
                           isimCtrl.clear();
                        });
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Besin Silindi")));
                      },
                      child: const Text("SİL", style: TextStyle(color: Colors.red)),
                    ),
                  ],
                ),
              );
            }

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, top: 20, left: 20, right: 20),
              child: Column(
                mainAxisSize: MainAxisSize.min, // İçerik kadar yer kapla
                children: [
                  // --- BAŞLIK VE KAPATMA ---
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Besin Seç veya Ekle", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                    ],
                  ),
                  const Divider(),

                  // --- 1. ARAMA VE LİSTELEME BÖLÜMÜ (YENİ) ---
                  TextField(
                    controller: aramaCtrl,
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: "Besin Ara (Örn: Yumurta)",
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                    ),
                    onChanged: (val) {
                      setModalState(() {}); // Her harfte ekranı yenile ki liste filtrelensin
                    },
                  ),
                  
                  const SizedBox(height: 10),

                  // Arama Sonuçları Listesi
                  SizedBox(
                    height: 200, // Listeyi biraz daha büyüttük, daha rahat görünsün
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('besinler')
                          .orderBy('isim')
                          .snapshots(),
                      builder: (context, snapshot) {
                        // Hata veya yüklenme durumu
                        if (snapshot.hasError) return const Text("Bir hata oluştu");
                        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());

                        // --- 1. ARAMA KUTUSU BOŞ MU KONTROLÜ ---
                        // Eğer kullanıcı henüz bir şey yazmadıysa listeyi gösterme!
                        if (aramaCtrl.text.isEmpty) {
                          return const Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search, size: 40, color: Colors.grey),
                                SizedBox(height: 10),
                                Text("Aramak istediğiniz besini yazın...", 
                                    style: TextStyle(color: Colors.grey)),
                              ],
                            ),
                          );
                        }
                        // ---------------------------------------

                        // Veriyi al ve filtrele
                        var tumBesinler = snapshot.data!.docs;
                        var filtrelenmisListe = tumBesinler.where((doc) {
                          var veri = doc.data() as Map<String, dynamic>;
                          String isim = veri['isim'].toString().toLowerCase();
                          // Türkçe karakter duyarlılığı için basit bir lowercase
                          return isim.contains(aramaCtrl.text.toLowerCase());
                        }).toList();

                        // Sonuç yoksa
                        if (filtrelenmisListe.isEmpty) {
                          return Center(
                            child: Text(
                              "'${aramaCtrl.text}' bulunamadı.\nAşağıdan yeni olarak ekleyebilirsiniz.",
                              textAlign: TextAlign.center,
                            ),
                          );
                        }

                        // Listeyi oluştur
                        return ListView.separated(
                          separatorBuilder: (c, i) => const Divider(height: 1),
                          itemCount: filtrelenmisListe.length,
                          itemBuilder: (context, index) {
                            var doc = filtrelenmisListe[index];
                            var data = doc.data() as Map<String, dynamic>;
                            bool seciliMi = secilenBesinID == doc.id;

                            return ListTile(
                              dense: true,
                              tileColor: seciliMi ? Colors.green.shade50 : null,
                              title: Text(data['isim'],
                                  style: TextStyle(
                                      fontWeight:
                                          seciliMi ? FontWeight.bold : FontWeight.normal)),
                              subtitle: Text("${data['kalori']} cal / 100g"),
                              leading: seciliMi
                                  ? const Icon(Icons.check_circle, color: Colors.green)
                                  : const Icon(Icons.restaurant_menu),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline,
                                    size: 20, color: Colors.grey),
                                onPressed: () => besiniSil(doc.id),
                              ),
                              onTap: () {
                                setModalState(() {
                                  secilenBesinReferansi = data;
                                  secilenBesinID = doc.id;
                                  isimCtrl.text = data['isim'];
                                  gramCtrl.text = "100"; // Varsayılan 100g
                                  hesapla();
                                  FocusScope.of(context).unfocus(); // Klavye kapansın
                                });
                              },
                            );
                          },
                        );
                      },
                    ),
                  ),

                  const Divider(),

                  // --- 2. DETAY VE DÜZENLEME BÖLÜMÜ ---
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                           Row(
                            children: [
                              Expanded(flex: 2, child: DropdownButtonFormField(value: seciliOgun, items: ogunler.map((e)=>DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v)=>setModalState(()=>seciliOgun=v!), decoration: _inputDecoration("Öğün"))),
                              const SizedBox(width: 10),
                              Expanded(flex: 1, child: TextField(controller: gramCtrl, keyboardType: TextInputType.number, onChanged: (v)=>setModalState(()=>hesapla()), decoration: _inputDecoration("Gram"))),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(controller: isimCtrl, decoration: _inputDecoration("Yemek Adı (Değiştirilebilir)")),
                          
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(child: _miniInput("Kalori", kaloriCtrl)), SizedBox(width:5),
                            Expanded(child: _miniInput("Prot", proteinCtrl)), SizedBox(width:5),
                            Expanded(child: _miniInput("Karb", karbCtrl)), SizedBox(width:5),
                            Expanded(child: _miniInput("Yağ", yagCtrl)),
                          ]),
                          
                          const SizedBox(height: 20),
                          
                          Row(
                            children: [
                              // GÜNCELLE BUTONU (Eğer veritabanından bir şey seçtiysek görünür)
                              if (secilenBesinID != null)
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () {
                                       // Seçili besini veritabanında güncelle
                                       FirebaseFirestore.instance.collection('besinler').doc(secilenBesinID).update({
                                         'isim': isimCtrl.text,
                                         'kalori': double.tryParse(kaloriCtrl.text) ?? 0,
                                         'protein': double.tryParse(proteinCtrl.text) ?? 0,
                                         'karb': double.tryParse(karbCtrl.text) ?? 0,
                                         'yag': double.tryParse(yagCtrl.text) ?? 0,
                                       });
                                       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Besin Veritabanında Güncellendi!")));
                                    },
                                    icon: const Icon(Icons.update),
                                    label: const Text("VT Güncelle"),
                                    style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                                  ),
                                ),
                              if (secilenBesinID != null) const SizedBox(width: 10),
                              
                              // GÜNLÜĞE EKLE BUTONU
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  onPressed: () {
                                     if (isimCtrl.text.isEmpty) return;
                                     
                                     // 1. Eğer yeni bir isimse ve ID yoksa, veritabanına da ekleyelim mi? (İsteğe bağlı)
                                     // Şimdilik sadece günlüğe ekliyoruz.
                                     
                                     Map<String, dynamic> yenenYemek = {
                                       'isim': isimCtrl.text,
                                       'ogun': seciliOgun,
                                       'kalori': double.tryParse(kaloriCtrl.text) ?? 0,
                                       'protein': double.tryParse(proteinCtrl.text) ?? 0,
                                       'karb': double.tryParse(karbCtrl.text) ?? 0,
                                       'yag': double.tryParse(yagCtrl.text) ?? 0,
                                       'gram': double.tryParse(gramCtrl.text) ?? 0,
                                     };

                                     setState(() {
                                       bugununYemekleri.add(yenenYemek);
                                     });
                                     _yemekleriKaydet(); 
                                     Navigator.pop(context);
                                     ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Afiyet olsun! Eklendi.")));
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.green,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 15)
                                  ),
                                  child: const Text("GÜNLÜĞE EKLE", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // YARDIMCI WIDGETLAR
  InputDecoration _inputDecoration(String label) => InputDecoration(labelText: label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: Colors.grey.shade50, isDense: true);
  Widget _miniInput(String label, TextEditingController c) => TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true));

  @override
  Widget build(BuildContext context) {
    var s = toplamlar;
    return Scaffold(
      appBar: AppBar(
        title: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => gunDegistir(-1)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Text("${seciliTarih.day}.${seciliTarih.month}.${seciliTarih.year}", style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          ),
          IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => gunDegistir(1)),
        ]),
      ),
      body: veriYukleniyor ? const Center(child: CircularProgressIndicator()) : SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            _buildKaloriKarti(s['kalori']!, mevcutHedefler['kalori']!),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: _buildMakroKart("Protein", s['protein']!, mevcutHedefler['protein']!, Colors.blue, "g")),
              const SizedBox(width: 10),
              Expanded(child: _buildMakroKart("Karb", s['karb']!, mevcutHedefler['karbonhidrat']!, Colors.orange, "g")),
              const SizedBox(width: 10),
              Expanded(child: _buildMakroKart("Yağ", s['yag']!, mevcutHedefler['yag']!, Colors.red, "g")),
            ]),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
              child: Column(children: [
                 _buildMikroBar("Şeker", s['seker']!, mevcutHedefler['seker']!, Colors.amber, "g"),
                 _buildMikroBar("Lif", s['lif']!, mevcutHedefler['lif']!, Colors.green, "g"),
                 _buildMikroBar("Sodyum", s['sodyum']!, mevcutHedefler['sodyum']!, Colors.grey, "mg"),
              ]),
            ),
            const SizedBox(height: 20),
            if (bugununYemekleri.isEmpty)
              const Padding(padding: EdgeInsets.all(20.0), child: Center(child: Text("Bugün henüz kayıt yok.", style: TextStyle(color: Colors.grey))))
            else
              ..._ogunleriListele(),
            const SizedBox(height: 80),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: yemekEklePenceresiAc,
        icon: const Icon(Icons.add),
        label: const Text("Yemek Ekle"),
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _buildKaloriKarti(double mevcut, double hedef) {
    double yuzde = (mevcut / hedef).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.tertiary], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [BoxShadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3), blurRadius: 10, offset: const Offset(0, 5))],
      ),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("Kalan Kalori", style: TextStyle(color: Colors.white70, fontSize: 14)),
          Text((hedef - mevcut).toInt().toString(), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
          Text("Hedef: ${hedef.toInt()}", style: const TextStyle(color: Colors.white60, fontSize: 12)),
        ]),
        Stack(alignment: Alignment.center, children: [
          SizedBox(width: 80, height: 80, child: CircularProgressIndicator(value: yuzde, strokeWidth: 8, backgroundColor: Colors.white24, valueColor: const AlwaysStoppedAnimation<Color>(Colors.white))),
          Text("${(yuzde * 100).toInt()}%", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ])
      ]),
    );
  }

  Widget _buildMakroKart(String baslik, double deger, double hedef, Color renk, String birim) {
    double yuzde = (deger / hedef).clamp(0.0, 1.0);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(baslik, style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        const SizedBox(height: 4),
        Text("${deger.toInt()}$birim", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        LinearProgressIndicator(value: yuzde, color: renk, backgroundColor: renk.withValues(alpha: 0.1), minHeight: 6, borderRadius: BorderRadius.circular(4)),
      ]),
    );
  }

  Widget _buildMikroBar(String baslik, double deger, double hedef, Color renk, String birim) {
    double yuzde = (deger / hedef).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(baslik, style: const TextStyle(fontSize: 14)),
          Text("${deger.toInt()} / ${hedef.toInt()} $birim", style: TextStyle(color: Colors.grey.shade600, fontSize: 12)),
        ]),
        const SizedBox(height: 6),
        LinearProgressIndicator(value: yuzde, color: renk, backgroundColor: renk.withValues(alpha: 0.15), minHeight: 8, borderRadius: BorderRadius.circular(4)),
      ]),
    );
  }

  List<Widget> _ogunleriListele() {
    // 1. Yemekleri öğünlerine göre grupluyoruz
    Map<String, List<Map<String, dynamic>>> gruplanmis = {};
    for (var y in bugununYemekleri) {
      if (!gruplanmis.containsKey(y['ogun'])) gruplanmis[y['ogun']] = [];
      gruplanmis[y['ogun']]!.add(y);
    }

    // 2. Gruplanmış listeyi ekrana basıyoruz
    return gruplanmis.entries.map((entry) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Öğün Başlığı (Sabah, Öğle vb.)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4),
            child: Text(entry.key,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 16))),
        
        // O öğüne ait yemeklerin listesi
        ...entry.value.map((yemek) => Card(
              elevation: 0,
              color: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8)),
                    child: const Icon(Icons.restaurant,
                        size: 20, color: Colors.orange)),
                title: Text(yemek['isim'],
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(
                    "${yemek['kalori'].toInt()} kcal | P: ${yemek['protein']}g"),
                
                // --- DEĞİŞİKLİK YAPILAN KISIM BURASI ---
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () {
                    // Silme İşlemi
                    setState(() {
                      bugununYemekleri.remove(yemek); // Listeden sil
                    });
                    _yemekleriKaydet(); // Yeni halini hafızaya kaydet
                    
                    // Kullanıcıya bilgi ver
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Yemek silindi"),
                        duration: Duration(seconds: 1),
                      ),
                    );
                  },
                ),
                // ----------------------------------------
              ),
            ))
      ]);
    }).toList();
  }
}

// ================== 2. PROFİL SAYFASI (EKSİKSİZ ve KAYDEDİLEBİLİR) ==================
class SayfaProfil extends StatefulWidget {
  const SayfaProfil({super.key});

  @override
  State<SayfaProfil> createState() => _SayfaProfilState();
}

class _SayfaProfilState extends State<SayfaProfil> {
  final Map<String, TextEditingController> _ctrls = {};
  bool _yukleniyor = true;

  @override
  void initState() {
    super.initState();
    _hedefVerileriniYukle();
  }

  // Hafızadaki hedefleri çekip kutucuklara yazar
  Future<void> _hedefVerileriniYukle() async {
    final prefs = await SharedPreferences.getInstance();
    String? jsonHedef = prefs.getString('kullanici_hedefleri');
    
    Map<String, double> aktifHedefler = {...varsayilanHedefler};
    
    if (jsonHedef != null) {
      Map<String, dynamic> decoded = jsonDecode(jsonHedef);
      aktifHedefler = decoded.map((key, value) => MapEntry(key, (value as num).toDouble()));
    }

    aktifHedefler.forEach((key, value) {
      _ctrls[key] = TextEditingController(text: value.toString());
    });

    setState(() => _yukleniyor = false);
  }

  // Yeni hedefleri hafızaya kaydeder
  Future<void> _kaydet() async {
    Map<String, double> yeniHedefler = {};
    _ctrls.forEach((key, ctrl) {
      yeniHedefler[key] = double.tryParse(ctrl.text) ?? 0;
    });

    final prefs = await SharedPreferences.getInstance();
    String jsonVeri = jsonEncode(yeniHedefler);

    // 1. Genel Hedefleri Güncelle (Gelecek günler için varsayılan bu olacak)
    await prefs.setString('kullanici_hedefleri', jsonVeri);

    // 2. BUGÜNÜN tarihine de bu hedefi "Mühürle"
    // Böylece yarın olduğunda, bugünün verisine baktığımızda bu hedefleri göreceğiz.
    DateTime now = DateTime.now();
    String bugunKey = "hedef_${now.year}-${now.month}-${now.day}";
    await prefs.setString(bugunKey, jsonVeri);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Hedefler güncellendi! (Geçmiş günler etkilenmez)"),
          behavior: SnackBarBehavior.floating
        )
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_yukleniyor) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      appBar: AppBar(title: const Text("Hedef Ayarları")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text("Burada belirlediğiniz hedefler cihazınıza kaydedilir.", style: TextStyle(color: Colors.grey)),
          _baslik("Ana Hedefler"),
          _input("Günlük Kalori", _ctrls['kalori']!, "kcal"),
          
          _baslik("Makro Besinler"),
          Row(children: [
            Expanded(child: _input("Protein", _ctrls['protein']!, "g")),
            const SizedBox(width: 10),
            Expanded(child: _input("Karb", _ctrls['karbonhidrat']!, "g")),
            const SizedBox(width: 10),
            Expanded(child: _input("Yağ", _ctrls['yag']!, "g")),
          ]),

          _baslik("Mikro Besinler"),
           Row(children: [
            Expanded(child: _input("Şeker", _ctrls['seker']!, "g")),
            const SizedBox(width: 10),
            Expanded(child: _input("Lif", _ctrls['lif']!, "g")),
          ]),
          const SizedBox(height: 10),
          _input("Sodyum", _ctrls['sodyum']!, "mg"),

          const SizedBox(height: 30),
          ElevatedButton(
            onPressed: _kaydet,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.black87,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
            ),
            child: const Text("HEDEFLERİ CİHAZA KAYDET"),
          ),
          const SizedBox(height: 50),
        ],
      ),
    );
  }

  Widget _baslik(String text) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 10), child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)));
  Widget _input(String label, TextEditingController c, String suffix) => Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: c, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: label, suffixText: suffix, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: Colors.white)));
}