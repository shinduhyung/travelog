// lib/screens/city_society_screen.dart

import 'package:flutter/material.dart';
import 'package:jidoapp/services/screen_tracking.dart';
import 'package:jidoapp/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:jidoapp/models/city_model.dart';
import 'package:jidoapp/providers/city_provider.dart';
import 'package:jidoapp/screens/city_history_screen.dart';
import 'package:jidoapp/screens/cities_screen.dart';
import 'package:jidoapp/widgets/stat_lock_guard.dart';
import 'package:jidoapp/widgets/city_rank_widgets.dart';


void _showCityModal(BuildContext context, City city) {
  final provider = Provider.of<CityProvider>(context, listen: false);
  final fullCity = provider.allCities.firstWhere(
        (c) => c.name == city.name && c.countryIsoA2.isNotEmpty,
    orElse: () => city,
  );
  showExternalCityDetailsModal(context, fullCity);
}

class _C{static const Color bg=Color(0xFFF7F7F5),surface=Colors.white,ink=Color(0xFF141414),inkMid=Color(0xFF5C5C5C),inkLight=Color(0xFFAAAAAA),divider=Color(0xFFE8E8E4);}

class RankingInfo{
  final String title,dataSourceKey;final IconData icon;final Color themeColor;
  final num Function(City) valueAccessor;final bool isAscendingBetter;
  const RankingInfo({required this.title,required this.icon,required this.themeColor,required this.valueAccessor,required this.dataSourceKey,this.isAscendingBetter=false});
}

class CitySocietyScreen extends StatelessWidget{
  const CitySocietyScreen({super.key});
  @override
  Widget build(BuildContext context){
    Localizations.maybeLocaleOf(context);
    return Theme(data:Theme.of(context).copyWith(scaffoldBackgroundColor:_C.bg,cardColor:_C.surface),
        child:DefaultTabController(length:2,child:Scaffold(backgroundColor:_C.bg,appBar:_AppBar(),
            body:const AnalyticsTabBarView(names: ['city_society', 'city_history'], children:[CitySocietyTabScreen(),CityHistoryTabScreen()]))));
  }
}

class _AppBar extends StatelessWidget implements PreferredSizeWidget{
  @override Size get preferredSize=>const Size.fromHeight(56);
  @override Widget build(BuildContext context)=>AppBar(backgroundColor:_C.surface,elevation:0,automaticallyImplyLeading:false,titleSpacing:0,
      bottom:PreferredSize(preferredSize:const Size.fromHeight(1),child:Container(height:1,color:_C.divider)),
      title:TabBar(tabs:[Tab(text:tr('Society')),Tab(text:tr('History'))],
          labelStyle:const TextStyle(fontSize:14,fontWeight:FontWeight.w700,letterSpacing:0.5),
          unselectedLabelStyle:const TextStyle(fontSize:14,fontWeight:FontWeight.w400,letterSpacing:0.5),
          labelColor:_C.ink,unselectedLabelColor:_C.inkLight,
          indicator:const UnderlineTabIndicator(borderSide:BorderSide(color:_C.ink,width:2),insets:EdgeInsets.symmetric(horizontal:24)),
          indicatorSize:TabBarIndicatorSize.tab));
}

class CitySocietyTabScreen extends StatelessWidget{
  const CitySocietyTabScreen({super.key});
  @override
  Widget build(BuildContext context)=>Consumer<CityProvider>(builder:(context,provider,child){
    if(provider.isLoading)return const Center(child:CircularProgressIndicator(strokeWidth:2,color:_C.ink));
    return SingleChildScrollView(physics:const BouncingScrollPhysics(),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const SizedBox(height:16),
      Padding(padding:const EdgeInsets.symmetric(horizontal:16),child:_RankCard(provider:provider)),
      const SizedBox(height:32),
    ]));
  });
}


class _RankCard extends StatefulWidget{final CityProvider provider;const _RankCard({required this.provider});@override State<_RankCard> createState()=>_RankCardState();}
class _RankCardState extends State<_RankCard>{
  late final List<RankingInfo> _ranks;late RankingInfo _sel;List<City> _list=[];
  @override void initState(){super.initState();
  _ranks=const[
    RankingInfo(title:'QS Student Cities',icon:Icons.school_outlined,themeColor:Color(0xFFD66B2A),valueAccessor:_vs,dataSourceKey:'student'),
    RankingInfo(title:'Safety Ranking',icon:Icons.security_outlined,themeColor:Color(0xFF3B5C7A),valueAccessor:_vsa,dataSourceKey:'safety'),
    RankingInfo(title:'Liveability',icon:Icons.favorite_outline,themeColor:Color(0xFFD64545),valueAccessor:_vl,dataSourceKey:'liveability'),
    RankingInfo(title:'Homicide Rate',icon:Icons.personal_injury_outlined,themeColor:Color(0xFF7A2A2A),valueAccessor:_vh,dataSourceKey:'homicide'),
    RankingInfo(title:'Surveillance',icon:Icons.videocam_outlined,themeColor:Color(0xFF5C5C5C),valueAccessor:_vsc,dataSourceKey:'surveillance'),
    RankingInfo(title:'Pollution',icon:Icons.cloud_off_outlined,themeColor:Color(0xFF7A5C3C),valueAccessor:_vp,dataSourceKey:'pollution'),
  ];
  _sel=_ranks.first;_prep();
  }
  static num _vs(City c)=>c.studentScore;static num _vsa(City c)=>c.safetyScore;static num _vl(City c)=>c.liveabilityScore;
  static num _vh(City c)=>c.homicideRate;static num _vsc(City c)=>c.surveillanceCameraCount;static num _vp(City c)=>c.pollutionScore;

  void _prep(){
    List<City> l;
    switch(_sel.dataSourceKey){
      case'student':l=widget.provider.studentCities.where((c)=>c.studentScore!=0).toList();break;
      case'safety':l=widget.provider.safetyCities.where((c)=>c.safetyScore!=0).toList();break;
      case'liveability':l=widget.provider.liveabilityCities.where((c)=>c.liveabilityScore!=0).toList();break;
      case'homicide':l=widget.provider.homicideCities.where((c)=>c.homicideRate!=0).toList();break;
      case'surveillance':l=widget.provider.surveillanceCities.where((c)=>c.surveillanceCameraCount!=0).toList();break;
      case'pollution':l=widget.provider.pollutionCities.where((c)=>c.pollutionScore!=0).toList();break;
      default:l=[];
    }
    l.sort((a,b)=>_sel.isAscendingBetter?_sel.valueAccessor(a).compareTo(_sel.valueAccessor(b)):_sel.valueAccessor(b).compareTo(_sel.valueAccessor(a)));
    setState(()=>_list=l.take(30).toList());
  }

  @override
  Widget build(BuildContext context){
    Localizations.maybeLocaleOf(context);
    final topVal=_list.isNotEmpty?_sel.valueAccessor(_list.first).toDouble():1.0;
    return Container(
      decoration:BoxDecoration(color:_C.surface,borderRadius:BorderRadius.circular(14),border:Border.all(color:_C.divider)),
      child:Column(children:[
        Container(padding:const EdgeInsets.all(12),decoration:const BoxDecoration(border:Border(bottom:BorderSide(color:_C.divider))),
          child:RankMetricDropdown<RankingInfo>(items:_ranks,value:_sel,label:(r)=>r.title,icon:(r)=>r.icon,onChanged:(r)=>setState((){_sel=r;_prep();})),
        ),
        SizedBox(height:360,child:StatLockGuard(
              statKey: 'city.society.${_sel.title}',
              locked: _ranks.indexOf(_sel) >= 1,
              child: _list.isEmpty
            ? Center(child:Text(tr('No data'),style:TextStyle(color:_C.inkLight)))
            :ListView.builder(physics:const BouncingScrollPhysics(),padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),itemCount:_list.length,itemBuilder:(context,index){
          final item=_list[index];final isV=widget.provider.visitedCities.contains(item.name);final rank=index+1;
          final val=_sel.valueAccessor(item);
          double barFrac=(val.toDouble()/topVal).clamp(0.0,1.0);
          if(_sel.isAscendingBetter)barFrac=1.0-barFrac;
          final barColor=widget.provider.useDefaultCityRankingBarColor?_sel.themeColor:cityRankContinentColor(item,fallback:_sel.themeColor);
          return CityRankRow(rank:rank,city:item,valueText:val.toStringAsFixed(1),barFraction:barFrac,visited:isV,barColor:barColor,onTap:()=>_showCityModal(context,item));
        }),
            ),
        ),
      ]),
    );
  }
}
