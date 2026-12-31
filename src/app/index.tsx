import { StyleSheet, Text, useColorScheme } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';

export default function HomeScreen() {
  const isDark = useColorScheme() === 'dark';
  const color = isDark ? '#F5F5F4' : '#1C1917';

  return (
    <SafeAreaView style={[styles.container, { backgroundColor: isDark ? '#1C1917' : '#FFFFFF' }]}>
      <Text style={[styles.title, { color }]}>Prayer App</Text>
      <Text style={[styles.body, { color }]}>Project setup is working.</Text>
    </SafeAreaView>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, alignItems: 'center', justifyContent: 'center', padding: 24 },
  title: { fontSize: 28, fontWeight: '600', marginBottom: 8 },
  body: { fontSize: 16 },
});
