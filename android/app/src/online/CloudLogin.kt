package dev.ritm

import android.content.Context
import androidx.credentials.*
import androidx.credentials.exceptions.GetCredentialException
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import com.google.firebase.auth.FirebaseAuth
import com.google.firebase.auth.GoogleAuthProvider

internal object CloudLogin {
    private fun client(c:Context):String? {
        val id=c.resources.getIdentifier("default_web_client_id","string",c.packageName)
        return if(id!=0) c.getString(id) else null
    }
    fun emailAvailable(c:Context) = com.google.firebase.FirebaseApp.getApps(c).isNotEmpty()
    fun email(c:MainActivity, method:String, address:String, password:String,
              success:(String?,String?)->Unit, fail:(String)->Unit) {
        if (!emailAvailable(c)) return fail("Вход по почте не подключён")
        val auth = FirebaseAuth.getInstance()
        if (method == "emailReset") {
            auth.sendPasswordResetEmail(address).addOnCompleteListener { task ->
                if (task.isSuccessful || task.exception is com.google.firebase.auth.FirebaseAuthInvalidUserException)
                    success(null, null)
                else fail("Не удалось отправить письмо. Проверь адрес и подключение к сети.")
            }
            return
        }
        val registration = method == "emailRegister"
        val request = if (registration) auth.createUserWithEmailAndPassword(address, password)
                      else auth.signInWithEmailAndPassword(address, password)
        request.addOnCompleteListener { task ->
            val user = if (task.isSuccessful) task.result?.user else null
            when {
                user != null -> success(user.uid, user.email ?: address)
                task.exception is com.google.firebase.FirebaseNetworkException -> fail("Проверь подключение к сети")
                registration -> fail("Не удалось создать аккаунт. Проверь пароль или попробуй войти.")
                else -> fail("Не удалось войти. Проверь почту и пароль.")
            }
        }
    }
    fun available(c:Context)=client(c)!=null
    fun logout(c:Context) { FirebaseAuth.getInstance().signOut() }
    fun start(c:MainActivity, success:(String,String?)->Unit, fail:(String)->Unit) {
        val id=client(c) ?: return fail("В Firebase не настроен Google")
        val request=GetCredentialRequest.Builder().addCredentialOption(
            GetSignInWithGoogleOption.Builder(id).build()).build()
        CredentialManager.create(c).getCredentialAsync(c,request,null,
            androidx.core.content.ContextCompat.getMainExecutor(c),
            object: CredentialManagerCallback<GetCredentialResponse,GetCredentialException>{
                override fun onError(e:GetCredentialException){fail("Вход через Google отменён или недоступен")}
                override fun onResult(result:GetCredentialResponse){
                    val token=runCatching { GoogleIdTokenCredential.createFrom(result.credential.data).idToken }
                        .getOrNull() ?: return fail("Не удалось подтвердить аккаунт Google")
                    FirebaseAuth.getInstance().signInWithCredential(GoogleAuthProvider.getCredential(token,null))
                        .addOnCompleteListener { task ->
                            val user=if(task.isSuccessful) task.result?.user else null
                            if(user==null) fail("Firebase не подтвердил вход")
                            else success(user.uid,user.displayName ?: user.email)
                        }
                }
            })
    }
}
