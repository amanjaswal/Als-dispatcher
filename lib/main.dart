import 'package:alsdispatcher/MVVM/Login/View/LoginView.dart';
import 'package:alsdispatcher/session_manager/session_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
   WidgetsFlutterBinding.ensureInitialized();

  await CommonStorageManager.instance.init();
  
  runApp(const ProviderScope(child: MyApp()));
}

final counterObserver = NotifierProvider<counter, int>(counter.new);

class counter extends Notifier<int>{
  @override
  int build(){
    return 0;
  }

  void increament(){
    state++;
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: LoginView(),
    );
  }
}

class MyHomePage extends ConsumerWidget {
  const MyHomePage({super.key});
 @override
  Widget build(BuildContext context, WidgetRef ref) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
      appBar: AppBar(
        // TRY THIS: Try changing the color here to a specific color (to
        // Colors.amber, perhaps?) and trigger a hot reload to see the AppBar
        // change color while the other colors stay the same.
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        // Here we take the value from the MyHomePage object that was created by
        // the App.build method, and use it to set our appbar title.
        title: Text(""),
      ),
      body: Center(
        // Center is a layout widget. It takes a single child and positions it
        // in the middle of the parent.
        child: Column(
          mainAxisAlignment: .center,
          children: <Widget>[
            const Text('You have pushed the button this many times:'),
            Consumer(builder: (context , ref , _){
              final count = ref.watch(counterObserver);
            return Text(
              '$count',
              key: const Key('counter'),
              style: Theme.of(context).textTheme.headlineMedium,
            );
            })
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: ()=> ref.read(counterObserver.notifier).increament(),
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ),
    );
  }
}
