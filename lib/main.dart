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
    
    // 1. Hedefleri Yükle (Düzeltildi: 'kayıtli' -> 'kayitli')
    String? kayitliHedefler = prefs.getString('kullanici_hedefleri');
    
    if (kayitliHedefler != null) {
      Map<String, dynamic> jsonHedef = jsonDecode(kayitliHedefler);
      mevcutHedefler = jsonHedef.map((key, value) => MapEntry(key, (value as num).toDouble()));
    }

    // 2. Günlük Yemeği Yükle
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
    final TextEditingController isimCtrl = TextEditingController();
    final TextEditingController gramCtrl = TextEditingController();
    final TextEditingController kaloriCtrl = TextEditingController();
    final TextEditingController proteinCtrl = TextEditingController();
    final TextEditingController karbCtrl = TextEditingController();
    final TextEditingController yagCtrl = TextEditingController();
    final TextEditingController sekerCtrl = TextEditingController();
    final TextEditingController lifCtrl = TextEditingController();
    final TextEditingController sodyumCtrl = TextEditingController();

    String seciliOgun = "Sabah Kahvaltısı";
    
    // DİKKAT: Soru işareti (?) koyduk ki başlangıçta boş olabilsin
    Map<String, dynamic>? secilenBesinReferansi; 

    final List<String> ogunler = [
      "Sabah Kahvaltısı", "Sabah Atıştırması", "Öğle Yemeği",
      "Öğle Atıştırması", "Akşam Yemeği", "Akşam Atıştırması"
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            
            void hesapla() {
              double girilenGram = double.tryParse(gramCtrl.text) ?? 0;
              
              // Sadece besin seçiliyse ve gram girildiyse hesapla
              if (secilenBesinReferansi != null && girilenGram > 0) {
                double referansGram = (secilenBesinReferansi!['birim_gram'] ?? 100).toDouble();
                double oran = girilenGram / referansGram;

                kaloriCtrl.text = ((secilenBesinReferansi!['kalori'] ?? 0) * oran).toStringAsFixed(1);
                proteinCtrl.text = ((secilenBesinReferansi!['protein'] ?? 0) * oran).toStringAsFixed(1);
                karbCtrl.text = ((secilenBesinReferansi!['karbonhidrat'] ?? 0) * oran).toStringAsFixed(1);
                yagCtrl.text = ((secilenBesinReferansi!['yag'] ?? 0) * oran).toStringAsFixed(1);
                sekerCtrl.text = ((secilenBesinReferansi!['seker'] ?? 0) * oran).toStringAsFixed(1);
                lifCtrl.text = ((secilenBesinReferansi!['lif'] ?? 0) * oran).toStringAsFixed(1);
                sodyumCtrl.text = ((secilenBesinReferansi!['sodyum'] ?? 0) * oran).toStringAsFixed(1);
              }
            }

            return Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom, top: 20, left: 20, right: 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text("Akıllı Yemek Ekle", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 15),

                    // --- AJAN KOD BAŞLANGICI (HATAYI BULACAK KISIM) ---
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance.collection('besinler').snapshots(),
                      builder: (context, snapshot) {
                        
                        // 1. Durum: Hata Varsa
                        if (snapshot.hasError) {
                          print("🔴 FIREBASE HATASI: ${snapshot.error}");
                          return Container(
                            padding: const EdgeInsets.all(10),
                            color: Colors.red.shade100,
                            child: Text("Hata: ${snapshot.error}", style: const TextStyle(color: Colors.red)),
                          );
                        }

                        // 2. Durum: Yükleniyorsa
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        // 3. Durum: Veri Yoksa veya Liste Boşsa
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                          print("🟠 VERİTABANI BOŞ VEYA KOLEKSİYON BULUNAMADI");
                          return Container(
                            padding: const EdgeInsets.all(10),
                            color: Colors.orange.shade100,
                            child: const Text("Veritabanında kayıtlı besin yok.\nLütfen Firebase'de 'besinler' koleksiyonunu kontrol et."),
                          );
                        }

                        // 4. Durum: Başarılı!
                        print("🟢 VERİ GELDİ! Toplam ${snapshot.data!.docs.length} besin bulundu.");
                        
                        List<DropdownMenuItem<String>> besinItems = [];
                        besinItems.add(const DropdownMenuItem(value: "manuel", child: Text("➕ Listede Yok / Manuel Giriş")));

                        for (var doc in snapshot.data!.docs) {
                          var data = doc.data() as Map<String, dynamic>;
                          String yemekAdi = data['isim'] ?? "İsimsiz";
                          besinItems.add(DropdownMenuItem(
                            value: doc.id,
                            child: Text("$yemekAdi (${data['birim_gram'] ?? 100}g)"),
                          ));
                        }

                        return DropdownButtonFormField<String>(
                          isExpanded: true,
                          decoration: _inputDecoration("Besin Ara..."),
                          items: besinItems,
                          onChanged: (val) {
                            setModalState(() {
                              if (val == "manuel") {
                                secilenBesinReferansi = null;
                                isimCtrl.clear(); gramCtrl.clear();
                                kaloriCtrl.clear(); proteinCtrl.clear(); karbCtrl.clear(); yagCtrl.clear();
                                sekerCtrl.clear(); lifCtrl.clear(); sodyumCtrl.clear();
                              } else {
                                var secilenDoc = snapshot.data!.docs.firstWhere((d) => d.id == val);
                                secilenBesinReferansi = secilenDoc.data() as Map<String, dynamic>;
                                
                                isimCtrl.text = secilenBesinReferansi!['isim'] ?? "";
                                gramCtrl.text = (secilenBesinReferansi!['birim_gram'] ?? 100).toString();
                                hesapla(); 
                              }
                            });
                          },
                        );
                      },
                    ),
                    // --- AJAN KOD BİTİŞİ ---

                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(flex: 2, child: DropdownButtonFormField(value: seciliOgun, items: ogunler.map((e)=>DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v)=>setModalState(()=>seciliOgun=v!), decoration: _inputDecoration("Öğün"))),
                        const SizedBox(width: 10),
                        Expanded(flex: 1, child: TextField(controller: gramCtrl, keyboardType: TextInputType.number, onChanged: (v)=>setModalState(()=>hesapla()), decoration: _inputDecoration("Gram"))),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(controller: isimCtrl, decoration: _inputDecoration("Yemek Adı")),
                    
                    const SizedBox(height: 15),
                    const Text("Makro Değerler", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    Row(children: [
                      Expanded(child: _miniInput("Kalori", kaloriCtrl)), SizedBox(width:5),
                      Expanded(child: _miniInput("Prot", proteinCtrl)), SizedBox(width:5),
                      Expanded(child: _miniInput("Karb", karbCtrl)), SizedBox(width:5),
                      Expanded(child: _miniInput("Yağ", yagCtrl)),
                    ]),
                    
                    const SizedBox(height: 10),
                    const Text("Mikro Değerler", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    Row(children: [
                      Expanded(child: _miniInput("Şeker", sekerCtrl)), SizedBox(width:5),
                      Expanded(child: _miniInput("Lif", lifCtrl)), SizedBox(width:5),
                      Expanded(child: _miniInput("Sodyum", sodyumCtrl)),
                    ]),

                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () {
                        // 1. İsim boşsa işlem yapma
                        if (isimCtrl.text.isEmpty) return;
                        
                        // 2. Yenen yemeği oluştur
                        Map<String, dynamic> yenenYemek = {
                          'isim': isimCtrl.text,
                          'ogun': seciliOgun,
                          'kalori': double.tryParse(kaloriCtrl.text) ?? 0,
                          'protein': double.tryParse(proteinCtrl.text) ?? 0,
                          'karb': double.tryParse(karbCtrl.text) ?? 0,
                          'yag': double.tryParse(yagCtrl.text) ?? 0,
                          'seker': double.tryParse(sekerCtrl.text) ?? 0,
                          'lif': double.tryParse(lifCtrl.text) ?? 0,
                          'sodyum': double.tryParse(sodyumCtrl.text) ?? 0,
                          // Gramajı da kaydedelim, ileride lazım olur
                          'gram': double.tryParse(gramCtrl.text) ?? 0,
                        };

                        // 3. Listeye ekle ve ekrani yenile (Ana sayfayı tetikler)
                        setState(() {
                          bugununYemekleri.add(yenenYemek);
                        });

                        // 4. Telefonun hafızasına kalıcı olarak yaz
                        _yemekleriKaydet();

                        // 5. Pencereyi kapat
                        Navigator.pop(context);
                        
                        // 6. Küçük bir bilgi mesajı göster
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text("Yemek günlüğüne eklendi!"), duration: Duration(seconds: 1)),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text("KAYDET"),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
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
    Map<String, List<Map<String, dynamic>>> gruplanmis = {};
    for (var y in bugununYemekleri) {
      if (!gruplanmis.containsKey(y['ogun'])) gruplanmis[y['ogun']] = [];
      gruplanmis[y['ogun']]!.add(y);
    }
    return gruplanmis.entries.map((entry) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4), child: Text(entry.key, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 16))),
        ...entry.value.map((yemek) => Card(
          elevation: 0, color: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.restaurant, size: 20, color: Colors.orange)),
            title: Text(yemek['isim'], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text("${yemek['kalori'].toInt()} kcal | P: ${yemek['protein']}g"),
            trailing: const Icon(Icons.arrow_forward_ios, size: 14, color: Colors.grey),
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
    await prefs.setString('kullanici_hedefleri', jsonEncode(yeniHedefler));

    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Hedefler kalıcı olarak kaydedildi! Uygulamayı yeniden başlatırsanız güncellenir."), behavior: SnackBarBehavior.floating));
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