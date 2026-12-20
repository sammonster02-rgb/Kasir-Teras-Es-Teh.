import 'package:flutter/material.dart';
import 'core/database/app_database.dart';
import 'core/utils/formatters.dart';

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});
  @override State<AppRoot> createState() => _AppRootState();
}
class _AppRootState extends State<AppRoot> {
  Map<String,Object?>? user;
  int? shiftId;
  @override Widget build(BuildContext context) {
    if (user == null) return LoginPage(onLogin:(u) async {
      final open = await AppDatabase.instance.db.query('shifts',where:'user_id=? AND closed_at IS NULL',whereArgs:[u['id']],limit:1);
      setState(() { user=u; shiftId=open.isEmpty?null:open.first['id'] as int; });
    });
    return HomePage(user:user!, shiftId:shiftId, onLogout:()=>setState(()=>user=null), onShift:(id)=>setState(()=>shiftId=id));
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key,required this.onLogin});
  final ValueChanged<Map<String,Object?>> onLogin;
  @override State<LoginPage> createState()=>_LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final pin=TextEditingController(); bool busy=false;
  Future<void> submit() async {
    setState(()=>busy=true);
    final u=await AppDatabase.instance.login(pin.text);
    if (!mounted) return;
    setState(()=>busy=false);
    if (u==null) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('PIN tidak sesuai'))); pin.clear(); return; }
    widget.onLogin(u);
  }
  @override Widget build(BuildContext context)=>Scaffold(body:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:360),child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
    const Icon(Icons.local_drink_rounded,size:64,color:Color(0xFF0F5B45)),
    Text('ES TEH TERAS',style:Theme.of(context).textTheme.headlineSmall),
    const SizedBox(height:8),const Text('Masukkan PIN untuk masuk'),
    const SizedBox(height:20),TextField(controller:pin,keyboardType:TextInputType.number,obscureText:true,maxLength:6,decoration:const InputDecoration(labelText:'PIN',prefixIcon:Icon(Icons.lock_outline)),onSubmitted:(_)=>submit()),
    FilledButton(onPressed:busy?null:submit,child:Text(busy?'Memeriksa...':'Masuk')),
    const SizedBox(height:12),const Text('PIN awal Owner: 123456  •  Kasir: 1111',style:TextStyle(fontSize:11))
  ])))));
}

class HomePage extends StatefulWidget {
  const HomePage({super.key,required this.user,required this.shiftId,required this.onLogout,required this.onShift});
  final Map<String,Object?> user; final int? shiftId; final VoidCallback onLogout; final ValueChanged<int?> onShift;
  @override State<HomePage> createState()=>_HomePageState();
}
class _HomePageState extends State<HomePage> {
  int tab=0; List<Map<String,Object?>> products=[]; final List<Map<String,dynamic>> cart=[];
  String category='Semua'; String query='';
  @override void initState(){super.initState();load();}
  Future<void> load() async { products=await AppDatabase.instance.catalog(); if(mounted)setState((){}); }
  int get total=>cart.fold(0,(s,i)=>s+(i['price'] as int)*(i['qty'] as int));
  Future<void> shiftDialog() async {
    final c=TextEditingController(text:'50000');
    final amount=await showDialog<int>(context:context,builder:(ctx)=>AlertDialog(title:Text(widget.shiftId==null?'Buka shift':'Tutup shift'),content:TextField(controller:c,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Nominal uang (Rp)')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,int.tryParse(c.text)??0),child:const Text('Simpan'))]));
    if(amount==null)return;
    if(widget.shiftId==null){final id=await AppDatabase.instance.db.insert('shifts',{'user_id':widget.user['id'],'opened_at':DateTime.now().millisecondsSinceEpoch,'opening_cash':amount});widget.onShift(id);}
    else {await AppDatabase.instance.db.update('shifts',{'closed_at':DateTime.now().millisecondsSinceEpoch,'closing_cash':amount},where:'id=?',whereArgs:[widget.shiftId]);widget.onShift(null);}
    if(mounted)setState((){});
  }
  Future<void> addProduct(Map<String,Object?> p) async {
    final sugar=ValueNotifier('Normal'); final ice=ValueNotifier('Normal');
    final ok=await showModalBottomSheet<bool>(context:context,isScrollControlled:true,builder:(ctx)=>Padding(padding:EdgeInsets.fromLTRB(20,20,20,MediaQuery.of(ctx).viewInsets.bottom+20),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text(p['name'] as String,style:Theme.of(ctx).textTheme.titleLarge),
      Text('${p['variant_name']} • ${rupiah(p['price'] as int)}'),
      const SizedBox(height:16),const Text('Gula'),ValueListenableBuilder(valueListenable:sugar,builder:(_,v,__)=>Wrap(children:['Normal','Less','Tanpa'].map((x)=>ChoiceChip(label:Text(x),selected:v==x,onSelected:(_)=>sugar.value=x)).toList())),
      const SizedBox(height:8),const Text('Es'),ValueListenableBuilder(valueListenable:ice,builder:(_,v,__)=>Wrap(children:['Normal','Less','Tanpa'].map((x)=>ChoiceChip(label:Text(x),selected:v==x,onSelected:(_)=>ice.value=x)).toList())),
      const SizedBox(height:16),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Tambah ke keranjang'))
    ])));
    if(ok==true){setState(()=>cart.add({'productId':p['id'],'variantId':p['variant_id'],'name':p['name'],'variant':p['variant_name'],'price':p['price'],'qty':1,'sugar':sugar.value,'ice':ice.value}));}
  }
  Future<void> checkout() async {
    if(widget.shiftId==null){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Buka shift terlebih dahulu')));return;}
    String method='tunai'; final cash=TextEditingController(text:'$total');
    final result=await showDialog<bool>(context:context,builder:(ctx)=>StatefulBuilder(builder:(ctx,setD)=>AlertDialog(title:const Text('Pembayaran'),content:Column(mainAxisSize:MainAxisSize.min,children:[
      Text(rupiah(total),style:Theme.of(ctx).textTheme.headlineSmall),
      DropdownButtonFormField<String>(value:method,items:const [DropdownMenuItem(value:'tunai',child:Text('Tunai')),DropdownMenuItem(value:'qris',child:Text('QRIS')),DropdownMenuItem(value:'transfer',child:Text('Transfer'))],onChanged:(v)=>setD(()=>method=v??'tunai')),
      if(method=='tunai')TextField(controller:cash,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Uang diterima'))
    ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Selesaikan'))])));
    if(result!=true)return;
    final received=int.tryParse(cash.text)??0;
    if(method=='tunai'&&received<total){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Uang diterima kurang')));return;}
    await AppDatabase.instance.saveSale(userId:widget.user['id'] as int,shiftId:widget.shiftId!,cart:cart,method:method,received:received,total:total);
    if(mounted){setState(()=>cart.clear());ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Transaksi berhasil 🎉')));}
  }
  @override Widget build(BuildContext context){
    final cats=['Semua',...products.map((e)=>e['category'] as String).toSet()];
    final filtered=products.where((p)=>(category=='Semua'||p['category']==category)&&(p['name'] as String).toLowerCase().contains(query.toLowerCase())).toList();
    return Scaffold(appBar:AppBar(title:const Text('Es Teh Teras Kasir'),actions:[IconButton(tooltip:'Shift',onPressed:shiftDialog,icon:Icon(widget.shiftId==null?Icons.play_circle_outline:Icons.stop_circle_outlined)),IconButton(tooltip:'Keluar',onPressed:widget.onLogout,icon:const Icon(Icons.logout))]),body:tab==0?Column(children:[
      Padding(padding:const EdgeInsets.all(12),child:TextField(decoration:const InputDecoration(prefixIcon:Icon(Icons.search),hintText:'Cari menu...'),onChanged:(v)=>setState(()=>query=v))),
      SizedBox(height:44,child:ListView(scrollDirection:Axis.horizontal,children:cats.map((c)=>Padding(padding:const EdgeInsets.symmetric(horizontal:4),child:ChoiceChip(label:Text(c),selected:category==c,onSelected:(_)=>setState(()=>category=c)))).toList())),
      Expanded(child:GridView.builder(padding:const EdgeInsets.all(12),gridDelegate:const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount:2,childAspectRatio:1.35,crossAxisSpacing:10,mainAxisSpacing:10),itemCount:filtered.length,itemBuilder:(ctx,i){final p=filtered[i];return Card(child:InkWell(borderRadius:BorderRadius.circular(16),onTap:()=>addProduct(p),child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[const Icon(Icons.local_cafe,color:Color(0xFF0F5B45),size:30),const SizedBox(height:8),Text('${p['name']} • ${p['variant_name']}',maxLines:2,overflow:TextOverflow.ellipsis,style:Theme.of(ctx).textTheme.titleMedium),Text(rupiah(p['price'] as int),style:TextStyle(color:Theme.of(ctx).colorScheme.secondary,fontWeight:FontWeight.bold))]))));})),
      if(cart.isNotEmpty)SafeArea(top:false,child:Padding(padding:const EdgeInsets.all(12),child:FilledButton(onPressed:checkout,child:Text('Bayar • ${cart.length} item • ${rupiah(total)}'))))
    ]):tab==1?HistoryPage():ReportPage(),
    bottomNavigationBar:NavigationBar(selectedIndex:tab,onDestinationSelected:(v)=>setState(()=>tab=v),destinations:const [NavigationDestination(icon:Icon(Icons.point_of_sale),label:'Kasir'),NavigationDestination(icon:Icon(Icons.receipt_long),label:'Riwayat'),NavigationDestination(icon:Icon(Icons.bar_chart),label:'Laporan')]));
  }
}

class HistoryPage extends StatefulWidget { const HistoryPage({super.key}); @override State<HistoryPage> createState()=>_HistoryPageState(); }
class _HistoryPageState extends State<HistoryPage>{
 List<Map<String,Object?>> rows=[];
 @override void initState(){super.initState();load();}
 Future<void> load()async{rows=await AppDatabase.instance.db.rawQuery("SELECT receipt_no,created_at,total,payment_method FROM transactions WHERE status='selesai' ORDER BY id DESC LIMIT 100");if(mounted)setState((){});}
 @override Widget build(BuildContext context)=>ListView(padding:const EdgeInsets.all(16),children:[Text('Riwayat transaksi',style:Theme.of(context).textTheme.headlineSmall),...rows.map((r)=>Card(child:ListTile(title:Text(r['receipt_no'] as String),subtitle:Text('${dateTimeLabel(r['created_at'] as int)} • ${r['payment_method']}'),trailing:Text(rupiah(r['total'] as int),style:const TextStyle(fontWeight:FontWeight.bold)))))]);
}
class ReportPage extends StatefulWidget {const ReportPage({super.key});@override State<ReportPage> createState()=>_ReportPageState();}
class _ReportPageState extends State<ReportPage>{
 int total=0,count=0;
 @override void initState(){super.initState();load();}
 Future<void> load()async{final r=await AppDatabase.instance.db.rawQuery("SELECT COALESCE(SUM(total),0) total,COUNT(*) count FROM transactions WHERE status='selesai' AND date(created_at/1000,'unixepoch','localtime')=date('now','localtime')");if(mounted)setState((){total=(r.first['total'] as num).toInt();count=(r.first['count'] as int);});}
 @override Widget build(BuildContext context)=>Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Laporan hari ini',style:Theme.of(context).textTheme.headlineSmall),const SizedBox(height:16),Card(child:ListTile(title:const Text('Omzet'),subtitle:Text('$count transaksi'),trailing:Text(rupiah(total),style:Theme.of(context).textTheme.titleLarge)))]));
}
